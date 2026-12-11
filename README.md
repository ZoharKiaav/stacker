# Stacker

**Stacker is the vKloud orchestration and control plane for deploying and operating VPStacks and customer application services.**

It is maintained by vKloud as a purpose-built derivative of Dokploy. Stacker is not the customer billing system and a VPStack is not merely a Docker Compose file. Stacker receives approved provisioning instructions from vPay, resolves the selected template and execution target, deploys the workload, returns customer-safe service endpoints, and manages the service lifecycle.

## Platform outcome

The complete vKloud platform is designed to make useful open-source business systems as easy to buy, deploy and operate as ordinary web hosting.

A customer should be able to:

1. Discover a hosting service, application service or VPStack on the public website.
2. Select a product, billing term, domain option and supported configuration.
3. Create an account and complete checkout in vPay.
4. Pay through an enabled payment gateway.
5. Have vPay create the billing and service records and send an idempotent provisioning request.
6. Have Stacker select the approved template, version and execution target.
7. Receive deployed applications with persistent storage, environment configuration, routing, TLS, health checks and customer-safe URLs.
8. Receive a fulfilment notification and see service details in the vPay client area.
9. Use the service without needing to understand Docker, Swarm, reverse proxies, certificates or server administration.
10. Request or trigger supported lifecycle actions such as reconciliation, suspension, unsuspension and termination.

## Platform components

### Public website

The public website is the discovery and acquisition layer. It explains the business outcomes, product families, service levels and onboarding path, then directs customers into the correct vPay product flow.

### vPay

vPay is the commercial and customer lifecycle layer. It owns products, pricing, accounts, checkout, payments, invoices, service records, domain ordering, provisioning intent, customer-visible properties and fulfilment communication.

### Stacker

Stacker is the infrastructure orchestration layer. It owns approved templates, execution targets, deployment operations, routing, generated endpoints, runtime state and infrastructure lifecycle actions.

### VPStacks

A VPStack is an outcome-focused, repeatable service product assembled from selected open-source applications and the infrastructure required to operate them. A VPStack can include:

- one or more applications and supporting services;
- container and Docker Compose definitions;
- environment variables and generated secrets;
- persistent storage and backup requirements;
- domains, routes, TLS and public URLs;
- health checks and readiness rules;
- customer-safe endpoint and credential metadata;
- operator documentation, support notes and recovery procedures;
- an approved template version and deployment policy.

Customers pay vKloud for hosted infrastructure, deployment, configuration, operation, storage, backups, monitoring, lifecycle management and support. Stacker remains the operator platform that delivers those services.

## Provisioning flow

```text
Public website
    -> vPay product and checkout
    -> payment and invoice lifecycle
    -> vPay service record
    -> versioned provisioning request
    -> Stacker template catalogue
    -> execution-target selection
    -> deployment operation
    -> domains, TLS and health verification
    -> customer-safe endpoints returned to vPay
    -> service activation and fulfilment notification
    -> client onboarding and ongoing lifecycle management
```

Provisioning is treated as a recoverable operation rather than a single fire-and-forget request. Repeated callbacks and retries must not create duplicate customer services or duplicate infrastructure. Failed and partial operations must remain visible and reconcilable.

## Product and platform boundary

| Area | vPay | Stacker |
| --- | --- | --- |
| Product catalogue and pricing | Owns | Exposes approved deployment catalogue metadata |
| Customer account and checkout | Owns | Not customer-facing |
| Payment, invoice and billing term | Owns | Receives required service identity and policy |
| Domain purchase flow | Owns registrar and billing lifecycle | Applies resulting routes and TLS configuration |
| Template definition and version | Selects approved product mapping | Owns deployable template and version lifecycle |
| Execution target | Sends policy and allowed selection | Resolves and operates the target |
| Deployment state | Displays customer-safe state | Owns infrastructure operation state |
| Endpoints and credentials | Stores and displays safe properties | Generates and returns safe properties |
| Suspend, unsuspend and terminate | Initiates lifecycle intent | Executes infrastructure action |
| Reconciliation and recovery | Reconciles billing service state | Reconciles runtime and operation state |

## Current implementation direction

The current vKloud work includes:

- a versioned vPay-to-Stacker provisioning contract;
- approved template catalogue selectors;
- multiple Stacker execution endpoints;
- customer-safe endpoint reporting;
- provisioning operation state and reconciliation;
- terminal fulfilment notifications;
- hosting and domain checkout integration;
- payment-led service activation;
- lifecycle actions covering deploy, status, suspend, unsuspend and terminate;
- repository-based image builds and controlled deployment through Stacker.

The first commercial proof is a real customer-shaped purchase and onboarding flow. A test customer buys one product in vPay, payment triggers automatic provisioning, Stacker deploys the selected workload, professional HTTPS endpoints are returned to vPay, fulfilment is sent, and the complete lifecycle is verified.

## Launch definition

Stacker and vPay are launch-ready when the following path passes as one connected system:

- product discovery and accurate public pricing;
- account creation and checkout;
- domain selection or customer-owned domain handling;
- invoice creation and successful payment;
- exactly-once service creation despite retries;
- deterministic template and target selection;
- successful deployment with persistent data;
- working DNS, HTTPS, health checks and customer-safe URLs;
- service activation only after provisioning success;
- fulfilment notification and useful client-area onboarding;
- support-ready logs and operator recovery actions;
- suspend, unsuspend, terminate and reconciliation tests;
- backup, restore, update and rollback verification;
- automated repository checks before release images are published.

The tracked implementation order is maintained in [`docs/VKLOUD-END-TO-END-LAUNCH-PLAN.md`](docs/VKLOUD-END-TO-END-LAUNCH-PLAN.md).

## Repository structure

- `apps/` contains the Stacker application workspaces.
- `packages/` contains shared packages and the server implementation.
- `openapi.json` contains the generated API description.
- `.github/workflows/` contains build, release and integration automation.
- `stacker-install-docs/` contains installation, update, backup, restore and recovery material.
- `.devcontainer/` contains the reproducible development-container definition.

## Development

The repository uses Node.js, pnpm workspaces, Biome and the existing Stacker test/build scripts.

```bash
pnpm install --frozen-lockfile
pnpm format-and-lint
pnpm typecheck
pnpm test
pnpm build
```

See `CONTRIBUTING.md` and the repository scripts for the current development workflow.

## Project status

Stacker is under active development as the vKloud orchestration platform. The immediate focus is completion and verification of the connected website -> vPay -> Stacker -> VPStack -> onboarding journey, followed by controlled launch and operational hardening.

## Maintainer

**vKloud**  
Founder and project lead: **Zohar Kiaav**

---

**Stacker: from paid order to running private business system.**
