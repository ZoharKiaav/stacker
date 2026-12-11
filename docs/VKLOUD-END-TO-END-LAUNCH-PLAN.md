# vKloud End-to-End Launch Plan

## 1. Required outcome

The project is complete when a customer can move from public discovery to a paid, provisioned and supported service without manual infrastructure assembly.

The reference journey is:

1. Customer discovers a product on the public website.
2. Customer enters vPay, creates an account and selects the product.
3. Customer chooses a billing term and domain path.
4. vPay validates the cart, creates the invoice and accepts payment.
5. vPay creates the correct service records exactly once.
6. vPay sends a versioned and idempotent provisioning request to Stacker.
7. Stacker validates the request, resolves the approved template and chooses the execution target.
8. Stacker deploys the applications, storage, generated configuration, routing and TLS.
9. Stacker verifies health and returns customer-safe endpoints and properties.
10. vPay activates the service, stores the returned properties and sends fulfilment.
11. The customer signs in, sees the service, opens the applications and follows onboarding guidance.
12. Operators can support, reconcile, suspend, unsuspend, terminate, back up, restore and roll back the service.

## 2. Source-of-truth systems

### Website

Owns:

- public product explanation;
- positioning and use cases;
- package comparison;
- calls to action;
- expectations for onboarding, support and managed service scope.

### vPay

Owns:

- customer identity and account;
- products and prices;
- checkout and cart validation;
- payment and invoice lifecycle;
- domain availability, registration and transfer workflow;
- billing service records;
- provisioning intent and retries;
- service activation state;
- customer-safe service properties;
- fulfilment and client-area presentation.

### Stacker

Owns:

- approved template catalogue;
- template versions;
- execution targets and target policy;
- deployment operations;
- runtime configuration and secrets generation;
- persistent volumes;
- routes, TLS and endpoints;
- operation state and infrastructure reconciliation;
- infrastructure lifecycle actions.

## 3. Verified completed foundation

The existing work provides the implementation base for:

- Hestia hosting provisioning lifecycle;
- Yoco payment adapter operation;
- Absolute Hosting registrar integration and retail checkout work;
- linked hosting and domain services;
- EPP separation between registration and transfer;
- registrar order idempotency and reconciliation;
- linked-service activation and failure recovery;
- vPay-to-Stacker provisioning contracts;
- multiple Stacker endpoints;
- approved template catalogue selectors;
- customer-safe endpoint actions;
- terminal fulfilment notification;
- MariaDB-backed vPay regression testing;
- Stacker image and vPay image publication through GitHub Actions.

These items remain subject to final connected acceptance testing. They are not reasons to rebuild the architecture.

## 4. Workstreams and implementation order

### Workstream A: repository truth and automated gates

1. Classify remaining vPay branches against `master`.
2. Classify vKloud-specific Stacker branches against `main`.
3. Record the launch baseline SHAs.
4. Add vPay pull-request CI with MariaDB.
5. Run PHPUnit without result caching.
6. Add Pint verification, Larastan, frontend build and a non-publishing Docker build.
7. Review Stacker CI coverage for Biome, typecheck, tests, workspace build and Docker build.
8. Prevent release-image publication from bypassing the validated build path.

Exit condition: every launch change has repeatable automated evidence before merge.

### Workstream B: catalogue, pricing and website hand-off

1. Define the launch product set.
2. Confirm product names, outcomes, billing terms and included resources.
3. Confirm infrastructure cost, support allowance, backup allowance and margin.
4. Define scaling and overage behaviour.
5. Confirm local and international currency presentation and exchange-rate policy.
6. Align website product cards with vPay products and IDs.
7. Ensure every website call to action enters the correct vPay flow.
8. Remove promises that the implemented onboarding cannot yet fulfil.

Exit condition: the public offer, vPay catalogue and actual provisioned service describe the same product.

### Workstream C: checkout and domain lifecycle

1. Verify account registration and sign-in.
2. Verify hosting-only checkout.
3. Verify VPStack checkout.
4. Verify domain-only checkout where offered.
5. Verify new registration, transfer and existing-domain paths.
6. Verify nameserver selection and normalisation.
7. Verify registrar availability and retail price presentation.
8. Verify cart totals, billing periods, invoice lines and taxes.
9. Verify duplicate form submission and callback behaviour.
10. Verify failed payment and retry behaviour.

Exit condition: every launch cart produces correct and recoverable commercial records.

### Workstream D: vPay-to-Stacker provisioning

1. Freeze the versioned request and response contract.
2. Verify authentication and authorisation.
3. Verify product-to-template mapping.
4. Verify template version selection.
5. Verify endpoint and execution-target policy.
6. Verify idempotency keys and duplicate request handling.
7. Verify accepted, running, succeeded, failed and cancelled operation states.
8. Verify timeout and retry rules.
9. Verify returned customer-safe properties.
10. Verify reconciliation after partial or terminal failure.

Exit condition: one billing service maps to one intended Stacker workload and remains recoverable.

### Workstream E: deployment and runtime

1. Deploy the first real ClientOps Starter customer-shaped VPStack.
2. Confirm every required application starts.
3. Confirm storage persists through restart and redeploy.
4. Confirm generated secrets are not exposed in customer-safe output.
5. Confirm professional hostnames are assigned.
6. Confirm DNS and TLS complete successfully.
7. Confirm readiness and health checks.
8. Confirm all public URLs work from outside the server.
9. Confirm logs identify the billing service and operation without exposing credentials.
10. Confirm capacity failure produces an actionable operation result.

Exit condition: the deployed service is usable, durable and supportable.

### Workstream F: fulfilment and onboarding

1. Activate the vPay service only after the required provisioning success condition.
2. Store all expected customer-safe endpoints and service metadata.
3. Send a fulfilment notification with the service URLs and next steps.
4. Display useful service details in the client area.
5. Provide initial access or password-setup instructions without exposing operator-only secrets.
6. Link product-specific onboarding material.
7. Explain support scope and the support route.
8. Verify the customer can complete first use without operator intervention.

Exit condition: a customer can move from payment confirmation to productive first use.

### Workstream G: lifecycle and recovery

1. Verify status refresh and reconciliation.
2. Verify suspend.
3. Verify unsuspend.
4. Verify terminate.
5. Verify payment-state transitions do not duplicate infrastructure actions.
6. Verify registrar and hosting companion services remain consistent.
7. Verify failed provisioning can be retried by an operator.
8. Verify backups and restoration.
9. Verify Stacker and vPay update procedures.
10. Verify rollback to known image SHAs.

Exit condition: the service can be operated through normal and failed states.

### Workstream H: launch operations

1. Finalise support channels and response expectations.
2. Finalise customer documentation and operator runbooks.
3. Configure monitoring, alerting and log retention.
4. Confirm backup schedules and restore ownership.
5. Confirm capacity thresholds and scaling procedure.
6. Complete security and secret-handling review.
7. Prepare launch release notes and rollback record.
8. Run staging acceptance from website to onboarding.
9. Run a controlled production smoke purchase.
10. Record the launch baseline and post-launch observation checklist.

Exit condition: launch can be operated as a business process, not only demonstrated as code.

## 5. Immediate implementation sequence

1. Finish the branch and code-gap audit for both authoritative repositories.
2. Add the vPay CI workflow on a dedicated branch and validate it through a pull request.
3. Inspect and close gaps in the first ClientOps Starter template and catalogue mapping.
4. Execute the full paid-service staging journey.
5. Fix only defects discovered in that journey.
6. Repeat until checkout, provisioning, endpoint return, fulfilment and lifecycle all pass.
7. Align the public website and onboarding documentation with the verified product.
8. Complete launch operations and release.

## 6. Responsibilities

### Copilot through the connected repositories

- inspect branches, commits, files, tests and workflows;
- create implementation branches;
- change repository files;
- add tests and CI;
- open and update pull requests;
- inspect diffs, reviews and check results available through GitHub;
- keep this plan aligned with actual implementation.

### Founder/operator

- provide credentials only through the appropriate secret stores;
- operate local, Codespaces, staging or VPS terminals when runtime access is required;
- complete real payment, registrar, DNS and browser acceptance steps;
- approve commercial product, pricing and support decisions;
- authorise production rollout and perform provider-level snapshot actions.

## 7. Definition of launch complete

Launch is complete when the selected launch product passes the entire journey twice without manual database correction or ad hoc infrastructure repair:

- once in staging with test-safe integrations;
- once as a controlled production smoke journey.

The evidence set must include the release SHAs, CI results, checkout and invoice result, provisioning operation, returned endpoints, fulfilment result, lifecycle checks, backup/restore result and rollback reference.

---

**End marker: Order accepted. System delivered. Customer onboarded.**
