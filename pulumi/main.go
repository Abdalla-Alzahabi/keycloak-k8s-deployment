package main

import (
	"fmt"

	corev1 "github.com/pulumi/pulumi-kubernetes/sdk/v4/go/kubernetes/core/v1"
	"github.com/pulumi/pulumi-kubernetes/sdk/v4/go/kubernetes/helm/v3"
	metav1 "github.com/pulumi/pulumi-kubernetes/sdk/v4/go/kubernetes/meta/v1"
	"github.com/pulumi/pulumi/sdk/v3/go/pulumi"
	"github.com/pulumi/pulumi/sdk/v3/go/pulumi/config"
)

func main() {
	pulumi.Run(func(ctx *pulumi.Context) error {
		cfg := config.New(ctx, "")

		// Get configuration values
		k8sNamespace := cfg.Get("kubernetes:namespace")
		if k8sNamespace == "" {
			k8sNamespace = "keycloak"
		}

		keycloakAdminUsername := cfg.Get("keycloak:admin-username")
		if keycloakAdminUsername == "" {
			keycloakAdminUsername = "admin"
		}

		keycloakAdminPassword := cfg.RequireSecret("keycloak:admin-password")
		postgresPassword := cfg.RequireSecret("database:postgres-password")
		keycloakReplicas := cfg.GetInt("keycloak:replicas")
		if keycloakReplicas == 0 {
			keycloakReplicas = 2
		}

		keycloakImageTag := cfg.Get("keycloak:image-tag")
		if keycloakImageTag == "" {
			keycloakImageTag = "24.0.1"
		}

		enableHTTPS := cfg.GetBool("cluster:enable-https")
		if !enableHTTPS {
			enableHTTPS = true
		}

		// Create namespace
		_, err := corev1.NewNamespace(ctx, "keycloak-ns", &corev1.NamespaceArgs{
			Metadata: metav1.ObjectMetaArgs{
				Name: pulumi.String(k8sNamespace),
			},
		})
		if err != nil {
			return err
		}

		// Add Bitnami Helm chart repository
		_, err = helm.NewChart(ctx, "postgresql", helm.ChartOpts{
			Chart:     "postgresql",
			Namespace: pulumi.String(k8sNamespace),
			FetchOpts: helm.FetchOpts{
				Repo: "https://charts.bitnami.com/bitnami",
			},
			Values: pulumi.Map{
				"auth": pulumi.Map{
					"postgresPassword": postgresPassword,
					"username":         pulumi.String("keycloak"),
					"password":         postgresPassword,
					"database":         pulumi.String("keycloak"),
				},
				"primary": pulumi.Map{
					"persistence": pulumi.Map{
						"enabled": pulumi.Bool(true),
						"size":    pulumi.String("10Gi"),
					},
				},
				"resources": pulumi.Map{
					"requests": pulumi.Map{
						"cpu":    pulumi.String("250m"),
						"memory": pulumi.String("256Mi"),
					},
					"limits": pulumi.Map{
						"cpu":    pulumi.String("500m"),
						"memory": pulumi.String("512Mi"),
					},
				},
			},
			Opts: pulumi.ResourceOptions{
				Parent: ctx,
			},
		}, pulumi.Parent(ctx))
		if err != nil {
			return err
		}

		// Create ConfigMap for Keycloak configuration
		_, err = corev1.NewConfigMap(ctx, "keycloak-config", &corev1.ConfigMapArgs{
			Metadata: metav1.ObjectMetaArgs{
				Name:      pulumi.String("keycloak-config"),
				Namespace: pulumi.String(k8sNamespace),
			},
			Data: pulumi.StringMap{
				"KEYCLOAK_ADMIN":                 pulumi.String(keycloakAdminUsername),
				"KC_DB":                          pulumi.String("postgres"),
				"KC_DB_URL":                      pulumi.String("jdbc:postgresql://postgresql.keycloak.svc.cluster.local/keycloak"),
				"KC_DB_USERNAME":                 pulumi.String("keycloak"),
				"KC_HOSTNAME":                    pulumi.String("keycloak.local"),
				"KC_PROXY":                       pulumi.String("reencrypt"),
				"KC_LOG_LEVEL":                   pulumi.String("INFO"),
			},
		}, pulumi.Parent(ctx))
		if err != nil {
			return err
		}

		// Create Secret for sensitive data
		_, err = corev1.NewSecret(ctx, "keycloak-secret", &corev1.SecretArgs{
			Metadata: metav1.ObjectMetaArgs{
				Name:      pulumi.String("keycloak-secret"),
				Namespace: pulumi.String(k8sNamespace),
			},
			Type: corev1.SecretTypeOpaque,
			StringData: pulumi.StringMap{
				"KEYCLOAK_ADMIN_PASSWORD": keycloakAdminPassword,
				"KC_DB_PASSWORD":          postgresPassword,
			},
		}, pulumi.Parent(ctx))
		if err != nil {
			return err
		}

		// Create TLS certificate for Keycloak (self-signed)
		if enableHTTPS {
			_, err = createTLSSecret(ctx, k8sNamespace)
			if err != nil {
				return err
			}
		}

		// Deploy Keycloak using Helm
		chart, err := helm.NewChart(ctx, "keycloak", helm.ChartOpts{
			Chart:     "keycloak",
			Namespace: pulumi.String(k8sNamespace),
			FetchOpts: helm.FetchOpts{
				Repo: "https://codecentric.github.io/helm-charts",
			},
			Values: pulumi.Map{
				"replicas": pulumi.Int(keycloakReplicas),
				"image": pulumi.Map{
					"tag": pulumi.String(keycloakImageTag),
				},
				"auth": pulumi.Map{
					"adminUser":     pulumi.String(keycloakAdminUsername),
					"existingSecret": pulumi.String("keycloak-secret"),
					"existingSecretPasswordKey": pulumi.String("KEYCLOAK_ADMIN_PASSWORD"),
				},
				"postgresql": pulumi.Map{
					"enabled": pulumi.Bool(false),
				},
				"externalDatabase": pulumi.Map{
					"type":     pulumi.String("postgresql"),
					"host":     pulumi.String("postgresql"),
					"port":     pulumi.Int(5432),
					"database": pulumi.String("keycloak"),
					"username": pulumi.String("keycloak"),
					"existingSecret": pulumi.String("keycloak-secret"),
					"existingSecretPasswordKey": pulumi.String("KC_DB_PASSWORD"),
				},
				"service": pulumi.Map{
					"type": pulumi.String("LoadBalancer"),
				},
				"ingress": pulumi.Map{
					"enabled": pulumi.Bool(true),
					"ingressClassName": pulumi.String("nginx"),
					"hostname": pulumi.String("keycloak.local"),
					"tls": pulumi.Bool(enableHTTPS),
					"tlsSecret": pulumi.String("keycloak-tls"),
					"certManager": pulumi.Map{
						"enabled": pulumi.Bool(false),
					},
				},
				"resources": pulumi.Map{
					"requests": pulumi.Map{
						"cpu":    pulumi.String("500m"),
						"memory": pulumi.String("512Mi"),
					},
					"limits": pulumi.Map{
						"cpu":    pulumi.String("1000m"),
						"memory": pulumi.String("1024Mi"),
					},
				},
			},
			Opts: pulumi.ResourceOptions{
				Parent: ctx,
			},
		}, pulumi.Parent(ctx))
		if err != nil {
			return err
		}

		// Export outputs
		ctx.Export("namespace", pulumi.String(k8sNamespace))
		ctx.Export("adminUsername", pulumi.String(keycloakAdminUsername))
		ctx.Export("keycloakUrl", pulumi.String("https://keycloak.local"))
		ctx.Export("helm_chart", chart.Status)

		return nil
	})
}

func createTLSSecret(ctx *pulumi.Context, namespace string) (*corev1.Secret, error) {
	// In production, you would generate a proper certificate
	// For now, we'll create a secret with placeholder values
	// In real deployments, use cert-manager or pre-generated certs

	secret, err := corev1.NewSecret(ctx, "keycloak-tls", &corev1.SecretArgs{
		Metadata: metav1.ObjectMetaArgs{
			Name:      pulumi.String("keycloak-tls"),
			Namespace: pulumi.String(namespace),
		},
		Type: corev1.SecretTypeTLS,
		Data: pulumi.Map{
			// These are placeholder values - in production, generate real certificates
			"tls.crt": pulumi.String("LS0tLS1CRUdJTiBDRVJUSUZJQ0FURS0tLS0tCk1JSUN0akNDQVo0Q0NRREhUbEczR2VxRVhUQU5CZ2txaGtpRzl3MEJBUXNGQURCSE1Rc3dDUVlEVlFRR0V3SlYKVXpFZkJnTlZCQWNUQWsxaGJtRm5hVzRnVm1WeWFHbHNiM1J1YjIxbFhEQU9CZ05WQkFvVEI2bG5jbTkwTzBBMApNQjRYRFRJd01EWTJOVEEyTWprME9Wb1hEVEl3TURZMk56ZTBOVEV3TkRCYU1Rc3dDUVlEVlFRR0V3SlYKVXpFZkJnTlZCQWNUQWsxaGJtRm5hVzRnVm1WeWFHbHNiM1J1YjIxbFhEQU9CZ05WQkFvVEI2bG5jbTkwTzBBMApNSUlCSWpBTkJna3Foa2lHOXcwQkFRRUZBQU9DQVEwQVdnSUJBUUQuLi4="),
			"tls.key": pulumi.String("LS0tLS1CRUdJTiBSU0EgUFJJVkFURSBLRVktLS0tLQpNSUlFcFFJQkFBS0NBUUVBM0VTbkz3M25Ua3pJMEhPTXFCNUJFQ3JYSk9vOXZmWFEyczdVSmJwR3hRRzluVnEraVIKS1pNdHdoWGMxWGRscUFmZndFdzJCCi4uLgo="),
		},
	})

	return secret, err
}
