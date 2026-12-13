-- easyCMDB example company: Brightline Retail (fictional).
--
-- Brightline Retail is a US/EU omnichannel retailer with about 140 stores,
-- three distribution centers, a web store, and a mobile app. This file loads
-- a full company inventory so you can demo easyCMDB from different seats:
--
--   Business user     Who owns the online store? What does "Brightline Rewards"
--                     do and who do I ask about it?          (Discover → Applications)
--   Developer         Where is checkout's repo, which AWS account runs stage,
--                     and what database does it use?         (application overview)
--   Help desk         Users can't reach the HR portal: who supports it, where's
--                     the runbook, and is it Azure or on-prem? (support_contact, runbook_url)
--   IT security       Which RESTRICTED apps hold PII? What runs in eu-west-1 for
--                     GDPR? What is still running for a retired app?
--                     (data_class, compliance, region, inactive records)
--   Project manager   What does the ERP touch across DC1, DC2 DR, and AWS?
--                     Which SaaS tools do we pay for and who owns each?
--                     (landscapes → environments → resources)
--
-- Naming convention (kept apart from the Greek-named lab data in seed.sql;
-- infrastructure carries the blr- prefix, applications use friendly names):
--   Landscape          blr-{provider}-{purpose}        blr-aws-commerce, blr-onprem-dc1
--   Application alias  {function}, no prefix           checkout, loyalty, github
--   Account name       {landscape}-{environment}       blr-aws-commerce-prod
--   Resource name      {component}-{environment}       checkout-api-prod
--   SaaS environment   {vendor}-{environment}          github-prod, salesforce-uat
--
-- SaaS vendors are hosting providers in their own right (GITHUB, SLACK, ...),
-- just like AWS or AZURE. In blr-saas, each environment is one vendor tenant,
-- so its provider account number is the vendor's org, tenant, or instance id.
--
-- Load after db/bootstrap.sql (seed.sql is optional; the two do not overlap):
--   psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/brightline-retail.sql
-- Safe to re-run: every insert skips rows that already exist.
--
-- All account numbers, subscription and tenant ids, hostnames, people, and
-- URLs are made up. Domains use the reserved .example TLD.
--
-- To remove everything this file added (hard delete, local use only):
--   DELETE FROM argus.resource r USING argus.landscape l
--     WHERE r.landscape_id = l.id AND l.name LIKE 'blr-%';
--   DELETE FROM argus.landscape_environment e USING argus.landscape l
--     WHERE e.landscape_id = l.id AND l.name LIKE 'blr-%';
--   DELETE FROM argus.landscape WHERE name LIKE 'blr-%';
--   DELETE FROM argus.application WHERE app_alias IN (
--     'atlassian', 'catalog', 'checkout', 'crowdstrike', 'customer-notify',
--     'data-lake', 'datadog', 'demand-forecast', 'entra-id', 'erp',
--     'exec-dashboards', 'file-shares', 'github', 'hr-portal', 'intranet',
--     'inventory', 'legacy-ecom', 'loyalty', 'microsoft-365', 'mobile-api',
--     'order-service', 'pagerduty', 'pos-backend', 'salesforce',
--     'servicenow', 'slack', 'store-ops', 'storefront', 'virtual-desktop',
--     'wms', 'workday');

-- ---------------------------------------------------------------------------
-- SaaS vendors as hosting providers (AWS, AZURE, GCP, ONPREM come from
-- bootstrap.sql). These are lookup rows, editable under Management. They are
-- left in place by the cleanup snippet above.
-- ---------------------------------------------------------------------------

INSERT INTO argus.hosting_provider (code, display_name, description, created_by)
VALUES
	('GITHUB', 'GitHub', 'SaaS: source control, CI, and code security', 'seed'),
	('SLACK', 'Slack', 'SaaS: team chat', 'seed'),
	('ATLASSIAN', 'Atlassian', 'SaaS: Jira and Confluence', 'seed'),
	('SERVICENOW', 'ServiceNow', 'SaaS: IT service management', 'seed'),
	('SALESFORCE', 'Salesforce', 'SaaS: CRM and customer service', 'seed'),
	('WORKDAY', 'Workday', 'SaaS: HR, payroll, and benefits', 'seed'),
	('MICROSOFT_365', 'Microsoft 365', 'SaaS: email, Teams, and Office', 'seed'),
	('DATADOG', 'Datadog', 'SaaS: monitoring and observability', 'seed'),
	('PAGERDUTY', 'PagerDuty', 'SaaS: on-call and incident paging', 'seed'),
	('CROWDSTRIKE', 'CrowdStrike', 'SaaS: endpoint detection and response', 'seed')
ON CONFLICT (code) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Applications
-- ---------------------------------------------------------------------------

INSERT INTO argus.application (
	app_alias,
	business_name,
	description,
	data_class,
	compliance,
	business_contact,
	development_contact,
	support_contact,
	source_repository,
	prod_url,
	runbook_url,
	created_by
)
SELECT
	v.app_alias,
	v.business_name,
	v.description,
	v.data_class,
	v.compliance,
	v.business_contact,
	v.development_contact,
	v.support_contact,
	v.source_repository,
	v.prod_url,
	v.runbook_url,
	'seed'
FROM (
	VALUES
		-- Digital commerce (AWS) -------------------------------------------
		(
			'storefront',
			'Brightline.com Storefront',
			'Customer web store for US and EU shoppers: browse, search, cart, and account pages. Next.js on ECS behind CloudFront. EU traffic is served from eu-west-1.',
			'CONFIDENTIAL',
			ARRAY['PII', 'CCPA', 'GDPR']::text[],
			'Maria Chen, VP Digital Commerce <maria.chen@brightline.example>',
			'Storefront Squad <storefront-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>; Slack #help-storefront',
			'https://github.com/brightline-example/storefront-web',
			'https://www.brightline.example',
			'https://wiki.brightline.example/runbooks/storefront'
		),
		(
			'checkout',
			'Checkout & Payments',
			'Checkout, payment authorization through the card processor, and refunds. Card numbers are never stored, only processor tokens.',
			'RESTRICTED',
			ARRAY['PII', 'SOC2', 'PCI_DSS']::text[],
			'Maria Chen, VP Digital Commerce <maria.chen@brightline.example>',
			'Payments Squad <payments-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>; P1s page Payments on-call in PagerDuty',
			'https://github.com/brightline-example/checkout-service',
			'https://www.brightline.example/checkout',
			'https://wiki.brightline.example/runbooks/checkout'
		),
		(
			'order-service',
			'Order Management',
			'Order lifecycle from placement through shipment, pickup, and returns. Publishes order events that feed the ERP and the warehouse system.',
			'CONFIDENTIAL',
			ARRAY['PII', 'CCPA', 'GDPR']::text[],
			'Darnell Price, Director of Fulfillment <darnell.price@brightline.example>',
			'Orders Squad <orders-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/order-service',
			NULL,
			'https://wiki.brightline.example/runbooks/order-service'
		),
		(
			'catalog',
			'Product Catalog & Pricing',
			'Product, price, and promotion API shared by the web store, the mobile app, and store registers.',
			'INTERNAL',
			ARRAY[]::text[],
			'Priya Natarajan, Director of Merchandising <priya.natarajan@brightline.example>',
			'Catalog Squad <catalog-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/catalog-api',
			NULL,
			'https://wiki.brightline.example/runbooks/catalog'
		),
		(
			'mobile-api',
			'Brightline App Backend',
			'Backend-for-frontend behind the iOS and Android apps: sign-in, wish lists, push notifications.',
			'CONFIDENTIAL',
			ARRAY['PII', 'CCPA', 'GDPR']::text[],
			'Maria Chen, VP Digital Commerce <maria.chen@brightline.example>',
			'Mobile Squad <mobile-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/mobile-bff',
			'https://api.brightline.example/mobile',
			'https://wiki.brightline.example/runbooks/mobile-api'
		),
		(
			'loyalty',
			'Brightline Rewards',
			'Loyalty program for about 4 million members: points, tiers, and member offers in store and online.',
			'CONFIDENTIAL',
			ARRAY['PII', 'CCPA', 'GDPR']::text[],
			'Jessica Alvarez, Director of Loyalty Marketing <jessica.alvarez@brightline.example>',
			'Loyalty Squad <loyalty-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>; member issues go to Customer Care',
			'https://github.com/brightline-example/loyalty-service',
			'https://www.brightline.example/rewards',
			'https://wiki.brightline.example/runbooks/loyalty'
		),
		(
			'customer-notify',
			'Customer Notifications',
			'Order confirmation, shipping, and marketing email and SMS, sent through Amazon SES and SNS.',
			'CONFIDENTIAL',
			ARRAY['PII', 'CCPA', 'GDPR']::text[],
			'Jessica Alvarez, Director of Loyalty Marketing <jessica.alvarez@brightline.example>',
			'Orders Squad <orders-dev@brightline.example>',
			'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/customer-notify',
			NULL,
			'https://wiki.brightline.example/runbooks/customer-notify'
		),
		(
			'inventory',
			'Inventory Availability',
			'Near-real-time stock across stores and distribution centers; powers "pick up in store". A bridge in DC1 streams warehouse stock to AWS.',
			'INTERNAL',
			ARRAY[]::text[],
			'Darnell Price, Director of Fulfillment <darnell.price@brightline.example>',
			'Supply Chain Engineering <supplychain-dev@brightline.example>',
			'Service Desk, Supply Chain L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/inventory-availability',
			NULL,
			'https://wiki.brightline.example/runbooks/inventory'
		),
		-- Data and analytics (AWS) -----------------------------------------
		(
			'data-lake',
			'Enterprise Data Lake',
			'S3 data lake with Glue and Redshift Serverless. Holds sales, inventory, and customer data for reporting and data science.',
			'RESTRICTED',
			ARRAY['PII', 'CCPA', 'GDPR', 'SOC2']::text[],
			'Tom Okafor, Chief Data Officer <tom.okafor@brightline.example>',
			'Data Platform Team <data-platform@brightline.example>',
			'Service Desk, Data L2 <servicedesk@brightline.example>; Slack #help-data',
			'https://github.com/brightline-example/data-lake',
			NULL,
			'https://wiki.brightline.example/runbooks/data-lake'
		),
		(
			'demand-forecast',
			'Demand Forecasting',
			'SageMaker models that forecast weekly demand per store and SKU, used to plan replenishment.',
			'INTERNAL',
			ARRAY[]::text[],
			'Priya Natarajan, Director of Merchandising <priya.natarajan@brightline.example>',
			'Data Science Team <data-science@brightline.example>',
			'Service Desk, Data L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/demand-forecast',
			NULL,
			'https://wiki.brightline.example/runbooks/demand-forecast'
		),
		(
			'exec-dashboards',
			'Executive Dashboards',
			'QuickSight dashboards for daily sales, margin, and store performance. Shows unreleased financials, so access is limited to leadership.',
			'CONFIDENTIAL',
			ARRAY['NDA']::text[],
			'Robert Haines, Corporate Controller <robert.haines@brightline.example>',
			'Data Platform Team <data-platform@brightline.example>',
			'Service Desk, Data L2 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/exec-dashboards',
			NULL,
			'https://wiki.brightline.example/runbooks/exec-dashboards'
		),
		-- Stores (Azure) -----------------------------------------------------
		(
			'pos-backend',
			'Store Point of Sale Backend',
			'Central services for the registers in all stores: transactions, price sync, tenders, and offline replay. Card data is encrypted at the PIN pad.',
			'RESTRICTED',
			ARRAY['PII', 'SOC2', 'PCI_DSS']::text[],
			'Linda Kowalski, VP Store Operations <linda.kowalski@brightline.example>',
			'Store Technology POS Team <pos-dev@brightline.example>',
			'Store Support Line, 24x7 <storesupport@brightline.example>, ext. 4400',
			'https://github.com/brightline-example/pos-backend',
			NULL,
			'https://wiki.brightline.example/runbooks/pos-backend'
		),
		(
			'store-ops',
			'Store Ops Portal',
			'Portal for store managers: staff schedules, task lists, shrink reports, and planograms.',
			'INTERNAL',
			ARRAY[]::text[],
			'Linda Kowalski, VP Store Operations <linda.kowalski@brightline.example>',
			'Store Technology Apps Team <storeapps-dev@brightline.example>',
			'Store Support Line, 24x7 <storesupport@brightline.example>, ext. 4400',
			'https://github.com/brightline-example/store-ops-portal',
			'https://storeops.brightline.example',
			'https://wiki.brightline.example/runbooks/store-ops'
		),
		-- Corporate and back office (Azure and on-premises) -----------------
		(
			'erp',
			'SAP S/4HANA ERP',
			'Finance, procurement, and general ledger. Runs in DC1 with HANA system replication to DC2 for disaster recovery.',
			'CONFIDENTIAL',
			ARRAY['SOC2']::text[],
			'Robert Haines, Corporate Controller <robert.haines@brightline.example>',
			'ERP Center of Excellence <erp-coe@brightline.example>',
			'Service Desk, ERP L2 <servicedesk@brightline.example>; month-end freeze in effect the last 3 business days',
			NULL,
			'https://erp.corp.brightline.example',
			'https://wiki.brightline.example/runbooks/erp'
		),
		(
			'wms',
			'Warehouse Management System',
			'Receiving, picking, packing, and shipping for the three distribution centers.',
			'INTERNAL',
			ARRAY[]::text[],
			'Darnell Price, Director of Fulfillment <darnell.price@brightline.example>',
			'Supply Chain Engineering <supplychain-dev@brightline.example>',
			'Service Desk, Supply Chain L2 <servicedesk@brightline.example>',
			NULL,
			'https://wms.corp.brightline.example',
			'https://wiki.brightline.example/runbooks/wms'
		),
		(
			'hr-portal',
			'Employee Self-Service Portal',
			'Pay stubs, benefits enrollment, and time off for employees. A front end to Workday; benefits enrollment includes health plan elections.',
			'CONFIDENTIAL',
			ARRAY['PII', 'PHI', 'HIPAA']::text[],
			'Angela Brooks, VP People <angela.brooks@brightline.example>',
			'Corporate Apps Team <corpapps-dev@brightline.example>',
			'Service Desk, Corporate Apps L1 <servicedesk@brightline.example>; HR questions go to hrhelp@brightline.example',
			'https://github.com/brightline-example/hr-portal',
			'https://me.brightline.example',
			'https://wiki.brightline.example/runbooks/hr-portal'
		),
		(
			'intranet',
			'The Lamp (Intranet)',
			'Company news, policies, and the employee directory.',
			'INTERNAL',
			ARRAY[]::text[],
			'Kevin Walsh, Director of Internal Communications <kevin.walsh@brightline.example>',
			'Corporate Apps Team <corpapps-dev@brightline.example>',
			'Service Desk, Corporate Apps L1 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/intranet',
			'https://lamp.brightline.example',
			'https://wiki.brightline.example/runbooks/intranet'
		),
		(
			'entra-id',
			'Workforce Identity (Entra ID)',
			'Single sign-on and MFA for every employee, synced from Active Directory in DC1 and federated to the SaaS apps.',
			'RESTRICTED',
			ARRAY['PII', 'SOC2']::text[],
			'Samuel Reyes, CISO <samuel.reyes@brightline.example>',
			'Identity & Access Team <iam@brightline.example>',
			'Service Desk, Identity L1 <servicedesk@brightline.example>; password resets at https://aka.brightline.example/reset',
			'https://github.com/brightline-example/identity-config',
			'https://myapps.brightline.example',
			'https://wiki.brightline.example/runbooks/entra-id'
		),
		(
			'virtual-desktop',
			'Virtual Desktops',
			'Azure Virtual Desktop for the customer care center and contractors.',
			'INTERNAL',
			ARRAY[]::text[],
			'Nadia Hassan, Director of Customer Care <nadia.hassan@brightline.example>',
			'End User Computing <euc@brightline.example>',
			'Service Desk, End User Computing L1 <servicedesk@brightline.example>',
			NULL,
			NULL,
			'https://wiki.brightline.example/runbooks/virtual-desktop'
		),
		(
			'file-shares',
			'Corporate File Shares',
			'Department file shares on NetApp in DC1, backed up nightly and replicated to DC2.',
			'CONFIDENTIAL',
			ARRAY['PII']::text[],
			'Kevin Walsh, Director of Internal Communications <kevin.walsh@brightline.example>',
			'Infrastructure Operations <infra-ops@brightline.example>',
			'Service Desk, Infrastructure L1 <servicedesk@brightline.example>',
			NULL,
			NULL,
			'https://wiki.brightline.example/runbooks/file-shares'
		),
		-- SaaS ---------------------------------------------------------------
		(
			'github',
			'GitHub Enterprise Cloud',
			'Source code, pull requests, Actions CI, and code scanning for all engineering teams.',
			'CONFIDENTIAL',
			ARRAY['SOC2']::text[],
			'Ravi Menon, VP Engineering <ravi.menon@brightline.example>',
			'Engineering Productivity <eng-productivity@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>; Slack #help-github',
			NULL,
			'https://github.com/brightline-example',
			'https://wiki.brightline.example/runbooks/github'
		),
		(
			'slack',
			'Slack Enterprise Grid',
			'Company chat and incident channels. Messages can include customer details shared during support.',
			'CONFIDENTIAL',
			ARRAY[]::text[],
			'Kevin Walsh, Director of Internal Communications <kevin.walsh@brightline.example>',
			'Collaboration Tools Team <collab-tools@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>',
			NULL,
			'https://brightline.enterprise.slack.com',
			'https://wiki.brightline.example/runbooks/slack'
		),
		(
			'atlassian',
			'Jira & Confluence',
			'Project tracking, sprint boards, roadmaps, and team documentation.',
			'INTERNAL',
			ARRAY[]::text[],
			'Grace Liu, Director of the Project Management Office <grace.liu@brightline.example>',
			'Collaboration Tools Team <collab-tools@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>',
			NULL,
			'https://brightline-example.atlassian.net',
			'https://wiki.brightline.example/runbooks/atlassian'
		),
		(
			'servicenow',
			'ServiceNow ITSM',
			'Service desk tickets, incidents, problems, and change approvals.',
			'CONFIDENTIAL',
			ARRAY['PII']::text[],
			'Omar Farouk, Director of IT Service Management <omar.farouk@brightline.example>',
			'ITSM Platform Team <itsm-platform@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>; if ServiceNow is down, call ext. 4357',
			NULL,
			'https://brightline.service-now.example',
			'https://wiki.brightline.example/runbooks/servicenow'
		),
		(
			'salesforce',
			'Salesforce Service Cloud',
			'Customer care cases, live chat, and the call center console.',
			'CONFIDENTIAL',
			ARRAY['PII', 'CCPA', 'GDPR']::text[],
			'Nadia Hassan, Director of Customer Care <nadia.hassan@brightline.example>',
			'CRM Team <crm-dev@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>',
			'https://github.com/brightline-example/salesforce-metadata',
			'https://brightline.my.salesforce.example',
			'https://wiki.brightline.example/runbooks/salesforce'
		),
		(
			'workday',
			'Workday HCM & Payroll',
			'System of record for employees: HR records, payroll, and benefits for US and EU staff.',
			'RESTRICTED',
			ARRAY['PII', 'PHI', 'HIPAA', 'GDPR', 'SOC2']::text[],
			'Angela Brooks, VP People <angela.brooks@brightline.example>',
			'HR Systems Team <hr-systems@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>; payroll issues go to payroll@brightline.example',
			NULL,
			'https://wd5.myworkday.example/brightline',
			'https://wiki.brightline.example/runbooks/workday'
		),
		(
			'microsoft-365',
			'Microsoft 365',
			'Email, Teams meetings, OneDrive, and Office apps for all employees.',
			'CONFIDENTIAL',
			ARRAY['PII']::text[],
			'Kevin Walsh, Director of Internal Communications <kevin.walsh@brightline.example>',
			'Collaboration Tools Team <collab-tools@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>',
			NULL,
			'https://outlook.office.example',
			'https://wiki.brightline.example/runbooks/m365'
		),
		(
			'datadog',
			'Datadog',
			'Infrastructure monitoring, APM, and log search for AWS, Azure, and DC1.',
			'INTERNAL',
			ARRAY[]::text[],
			'Ravi Menon, VP Engineering <ravi.menon@brightline.example>',
			'Site Reliability Engineering <sre@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>; Slack #help-observability',
			'https://github.com/brightline-example/datadog-monitors',
			'https://brightline.us5.datadoghq.example',
			'https://wiki.brightline.example/runbooks/datadog'
		),
		(
			'pagerduty',
			'PagerDuty',
			'On-call schedules, escalation policies, and paging for every production service.',
			'INTERNAL',
			ARRAY[]::text[],
			'Ravi Menon, VP Engineering <ravi.menon@brightline.example>',
			'Site Reliability Engineering <sre@brightline.example>',
			'Service Desk, SaaS L1 <servicedesk@brightline.example>',
			NULL,
			'https://brightline.pagerduty.example',
			'https://wiki.brightline.example/runbooks/pagerduty'
		),
		(
			'crowdstrike',
			'CrowdStrike Falcon',
			'Endpoint detection and response on laptops, servers, and store registers.',
			'RESTRICTED',
			ARRAY['SOC2']::text[],
			'Samuel Reyes, CISO <samuel.reyes@brightline.example>',
			'Security Operations <secops@brightline.example>',
			'Security Operations on-call <secops@brightline.example>; report incidents in Slack #sec-incidents',
			NULL,
			'https://falcon.us-2.crowdstrike.example',
			'https://wiki.brightline.example/runbooks/crowdstrike'
		)
) AS v (
	app_alias,
	business_name,
	description,
	data_class,
	compliance,
	business_contact,
	development_contact,
	support_contact,
	source_repository,
	prod_url,
	runbook_url
)
WHERE NOT EXISTS (
	SELECT 1 FROM argus.application a WHERE a.app_alias = v.app_alias
);

-- A retired application, so soft-delete history and leftover resources show up.
INSERT INTO argus.application (
	app_alias,
	business_name,
	description,
	data_class,
	compliance,
	business_contact,
	development_contact,
	support_contact,
	source_repository,
	prod_url,
	runbook_url,
	is_active,
	created_by,
	deleted_by
)
SELECT
	'legacy-ecom',
	'Legacy Storefront (Magento)',
	'Retired in March 2026 after the move to the new storefront (alias storefront). Its database server in DC1 stays up read-only for order history lookups until March 2027.',
	'CONFIDENTIAL',
	ARRAY['PII', 'CCPA']::text[],
	'Maria Chen, VP Digital Commerce <maria.chen@brightline.example>',
	'Storefront Squad <storefront-dev@brightline.example>',
	'Service Desk, Digital Commerce L2 <servicedesk@brightline.example>',
	'https://github.com/brightline-example/legacy-magento',
	NULL,
	'https://wiki.brightline.example/runbooks/legacy-ecom',
	false,
	'seed',
	'seed'
WHERE NOT EXISTS (
	SELECT 1 FROM argus.application a WHERE a.app_alias = 'legacy-ecom'
);

-- ---------------------------------------------------------------------------
-- Landscapes
-- ---------------------------------------------------------------------------

INSERT INTO argus.landscape (
	name,
	description,
	organization,
	devops_contact,
	data_class,
	runbook_url,
	iac_repository,
	created_by
)
SELECT
	v.name,
	v.description,
	v.organization,
	v.devops_contact,
	v.data_class,
	v.runbook_url,
	v.iac_repository,
	'seed'
FROM (
	VALUES
		(
			'blr-aws-commerce',
			'AWS accounts for the customer-facing commerce platform: storefront, checkout, orders, loyalty, and the mobile backend.',
			'Brightline Digital',
			'Digital Platform Team <digital-platform@brightline.example>',
			'RESTRICTED',
			'https://wiki.brightline.example/runbooks/landscapes/aws-commerce',
			'https://github.com/brightline-example/infra-aws-commerce'
		),
		(
			'blr-aws-data',
			'AWS accounts for the data lake, warehouse, BI, and machine learning.',
			'Brightline Data & Analytics',
			'Data Platform Team <data-platform@brightline.example>',
			'RESTRICTED',
			'https://wiki.brightline.example/runbooks/landscapes/aws-data',
			'https://github.com/brightline-example/infra-aws-data'
		),
		(
			'blr-aws-security',
			'Organization-wide AWS security tooling and the log archive account. Read-only for everyone outside Security.',
			'Brightline Information Security',
			'Cloud Security Team <cloud-security@brightline.example>',
			'RESTRICTED',
			'https://wiki.brightline.example/runbooks/landscapes/aws-security',
			'https://github.com/brightline-example/infra-aws-security'
		),
		(
			'blr-azure-corp',
			'Azure subscriptions for corporate IT: identity, HR portal, intranet, and virtual desktops.',
			'Brightline Corporate IT',
			'Corporate Cloud Team <corp-cloud@brightline.example>',
			'CONFIDENTIAL',
			'https://wiki.brightline.example/runbooks/landscapes/azure-corp',
			'https://github.com/brightline-example/infra-azure-corp'
		),
		(
			'blr-azure-stores',
			'Azure subscriptions for store systems: the POS backend and the store manager portal. Stores connect over SD-WAN.',
			'Brightline Store Technology',
			'Store Technology Platform <store-platform@brightline.example>',
			'RESTRICTED',
			'https://wiki.brightline.example/runbooks/landscapes/azure-stores',
			'https://github.com/brightline-example/infra-azure-stores'
		),
		(
			'blr-onprem-dc1',
			'Primary data center in Columbus, Ohio: ERP, warehouse system, file shares, and Active Directory.',
			'Brightline Infrastructure',
			'Infrastructure Operations <infra-ops@brightline.example>',
			'CONFIDENTIAL',
			'https://wiki.brightline.example/runbooks/landscapes/onprem-dc1',
			'https://github.com/brightline-example/infra-ansible-dc'
		),
		(
			'blr-onprem-dc2',
			'Disaster recovery site in Indianapolis, Indiana. Warm standby for the ERP and warehouse system; DR test every April and October.',
			'Brightline Infrastructure',
			'Infrastructure Operations <infra-ops@brightline.example>',
			'CONFIDENTIAL',
			'https://wiki.brightline.example/runbooks/landscapes/onprem-dc2',
			'https://github.com/brightline-example/infra-ansible-dc'
		),
		(
			'blr-saas',
			'Vendor-hosted SaaS the company pays for. Each environment is one vendor tenant, with the vendor as its hosting provider; renewals are tracked by Vendor Management.',
			'Brightline IT Vendor Management',
			'SaaS Administration <saas-admin@brightline.example>',
			'CONFIDENTIAL',
			'https://wiki.brightline.example/runbooks/landscapes/saas',
			NULL
		)
) AS v (
	name,
	description,
	organization,
	devops_contact,
	data_class,
	runbook_url,
	iac_repository
)
WHERE NOT EXISTS (
	SELECT 1 FROM argus.landscape l WHERE l.name = v.name
);

-- ---------------------------------------------------------------------------
-- Environments (one per cloud account, subscription, cluster, or tenant set)
-- ---------------------------------------------------------------------------

INSERT INTO argus.landscape_environment (
	landscape_id,
	environment_name,
	hosting_provider,
	provider_account_name,
	provider_account_number,
	direct_link,
	created_by
)
SELECT
	l.id,
	v.environment_name,
	v.hosting_provider,
	v.provider_account_name,
	v.provider_account_number,
	v.direct_link,
	'seed'
FROM (
	VALUES
		('blr-aws-commerce', 'dev', 'AWS', 'blr-aws-commerce-dev', '210000000101', 'https://brightline-example.awsapps.com/start'),
		('blr-aws-commerce', 'stage', 'AWS', 'blr-aws-commerce-stage', '210000000102', 'https://brightline-example.awsapps.com/start'),
		('blr-aws-commerce', 'prod', 'AWS', 'blr-aws-commerce-prod', '210000000103', 'https://brightline-example.awsapps.com/start'),
		('blr-aws-data', 'dev', 'AWS', 'blr-aws-data-dev', '210000000201', 'https://brightline-example.awsapps.com/start'),
		('blr-aws-data', 'prod', 'AWS', 'blr-aws-data-prod', '210000000202', 'https://brightline-example.awsapps.com/start'),
		('blr-aws-security', 'security-tooling', 'AWS', 'blr-aws-security-security-tooling', '210000000301', 'https://brightline-example.awsapps.com/start'),
		('blr-aws-security', 'log-archive', 'AWS', 'blr-aws-security-log-archive', '210000000302', 'https://brightline-example.awsapps.com/start'),
		('blr-azure-corp', 'dev', 'AZURE', 'blr-azure-corp-dev', '6b1e0000-0000-4000-a000-00000000c101', 'https://portal.azure.com/#@brightline.example/resource/subscriptions/6b1e0000-0000-4000-a000-00000000c101'),
		('blr-azure-corp', 'prod', 'AZURE', 'blr-azure-corp-prod', '6b1e0000-0000-4000-a000-00000000c102', 'https://portal.azure.com/#@brightline.example/resource/subscriptions/6b1e0000-0000-4000-a000-00000000c102'),
		('blr-azure-stores', 'test', 'AZURE', 'blr-azure-stores-test', '6b1e0000-0000-4000-a000-00000000a101', 'https://portal.azure.com/#@brightline.example/resource/subscriptions/6b1e0000-0000-4000-a000-00000000a101'),
		('blr-azure-stores', 'prod', 'AZURE', 'blr-azure-stores-prod', '6b1e0000-0000-4000-a000-00000000a102', 'https://portal.azure.com/#@brightline.example/resource/subscriptions/6b1e0000-0000-4000-a000-00000000a102'),
		('blr-onprem-dc1', 'test', 'ONPREM', 'blr-onprem-dc1-test', 'DC1-VSPHERE-TEST', 'https://vcenter-dc1.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', 'ONPREM', 'blr-onprem-dc1-prod', 'DC1-VSPHERE-PROD', 'https://vcenter-dc1.corp.brightline.example'),
		('blr-onprem-dc2', 'dr', 'ONPREM', 'blr-onprem-dc2-dr', 'DC2-VSPHERE-DR', 'https://vcenter-dc2.corp.brightline.example'),
		('blr-saas', 'github-prod', 'GITHUB', 'blr-saas-github-prod', 'brightline-example', 'https://github.com/organizations/brightline-example/settings'),
		('blr-saas', 'slack-prod', 'SLACK', 'blr-saas-slack-prod', 'E0BLR000001', 'https://brightline.enterprise.slack.com/admin'),
		('blr-saas', 'atlassian-prod', 'ATLASSIAN', 'blr-saas-atlassian-prod', 'brightline-example.atlassian.net', 'https://admin.atlassian.example/o/brightline'),
		('blr-saas', 'servicenow-prod', 'SERVICENOW', 'blr-saas-servicenow-prod', 'brightline', 'https://brightline.service-now.example'),
		('blr-saas', 'servicenow-dev', 'SERVICENOW', 'blr-saas-servicenow-dev', 'brightlinedev', 'https://brightlinedev.service-now.example'),
		('blr-saas', 'salesforce-prod', 'SALESFORCE', 'blr-saas-salesforce-prod', '00D5e000000BLRPRD', 'https://brightline.my.salesforce.example/setup'),
		('blr-saas', 'salesforce-uat', 'SALESFORCE', 'blr-saas-salesforce-uat', '00D5e000000BLRUAT', 'https://brightline--uat.sandbox.my.salesforce.example/setup'),
		('blr-saas', 'workday-prod', 'WORKDAY', 'blr-saas-workday-prod', 'brightline', 'https://wd5.myworkday.example/brightline'),
		('blr-saas', 'workday-impl', 'WORKDAY', 'blr-saas-workday-impl', 'brightline_impl', 'https://wd5-impl.myworkday.example/brightline'),
		('blr-saas', 'm365-prod', 'MICROSOFT_365', 'blr-saas-m365-prod', '6b1e0000-0000-4000-a000-0000000e1d01', 'https://admin.microsoft.example'),
		('blr-saas', 'datadog-prod', 'DATADOG', 'blr-saas-datadog-prod', 'brightline-us5', 'https://brightline.us5.datadoghq.example/organization-settings'),
		('blr-saas', 'pagerduty-prod', 'PAGERDUTY', 'blr-saas-pagerduty-prod', 'brightline', 'https://brightline.pagerduty.example/account'),
		('blr-saas', 'crowdstrike-prod', 'CROWDSTRIKE', 'blr-saas-crowdstrike-prod', 'BLR00000000000000000000000000001-A1', 'https://falcon.us-2.crowdstrike.example')
) AS v (
	landscape_name,
	environment_name,
	hosting_provider,
	provider_account_name,
	provider_account_number,
	direct_link
)
JOIN argus.landscape l ON l.name = v.landscape_name
WHERE NOT EXISTS (
	SELECT 1
	FROM argus.landscape_environment e
	WHERE e.landscape_id = l.id
		AND e.environment_name = v.environment_name
);

-- ---------------------------------------------------------------------------
-- Resources
--
-- APPLICATION scope: owned by one application.
-- ENVIRONMENT scope: shared by everything in that account (networks,
-- clusters, firewalls, security tooling), so application is NULL.
-- ---------------------------------------------------------------------------

INSERT INTO argus.resource (
	landscape_id,
	landscape_environment_id,
	application_id,
	resource_scope,
	name,
	description,
	region,
	service,
	resource_type,
	provider_resource_id,
	created_by
)
SELECT
	l.id,
	e.id,
	a.id,
	v.resource_scope,
	v.name,
	v.description,
	v.region,
	v.service,
	v.resource_type,
	v.provider_resource_id,
	'seed'
FROM (
	VALUES
		-- blr-aws-commerce / prod (210000000103) ---------------------------
		('blr-aws-commerce', 'prod', NULL, 'ENVIRONMENT', 'commerce-vpc-prod', 'Shared VPC for the commerce workloads in us-east-1.', 'us-east-1', 'vpc', 'vpc', 'arn:aws:ec2:us-east-1:210000000103:vpc/vpc-0c0ffee000000a103'),
		('blr-aws-commerce', 'prod', NULL, 'ENVIRONMENT', 'commerce-vpc-prod-eu', 'Shared VPC for EU workloads. EU customer data stays in this region.', 'eu-west-1', 'vpc', 'vpc', 'arn:aws:ec2:eu-west-1:210000000103:vpc/vpc-0c0ffee000000e103'),
		('blr-aws-commerce', 'prod', NULL, 'ENVIRONMENT', 'commerce-ecs-prod', 'Shared ECS cluster (Fargate) for commerce services.', 'us-east-1', 'ecs', 'cluster', 'arn:aws:ecs:us-east-1:210000000103:cluster/commerce-prod'),
		('blr-aws-commerce', 'prod', NULL, 'ENVIRONMENT', 'commerce-waf-prod', 'WAF web ACL in front of every public endpoint: bot control and rate limits.', 'global', 'wafv2', 'web-acl', 'arn:aws:wafv2:us-east-1:210000000103:global/webacl/commerce-prod/1a2b3c4d'),
		('blr-aws-commerce', 'prod', 'storefront', 'APPLICATION', 'storefront-web-prod', 'Next.js storefront, 6 to 40 Fargate tasks.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000103:service/commerce-prod/storefront-web'),
		('blr-aws-commerce', 'prod', 'storefront', 'APPLICATION', 'storefront-web-prod-eu', 'EU copy of the storefront for GDPR data residency.', 'eu-west-1', 'ecs', 'service', 'arn:aws:ecs:eu-west-1:210000000103:service/commerce-prod-eu/storefront-web'),
		('blr-aws-commerce', 'prod', 'storefront', 'APPLICATION', 'storefront-cdn-prod', 'CloudFront distribution for www.brightline.example.', 'global', 'cloudfront', 'distribution', 'arn:aws:cloudfront::210000000103:distribution/EBLRSTOREPROD1'),
		('blr-aws-commerce', 'prod', 'storefront', 'APPLICATION', 'storefront-assets-prod', 'Product images and static assets.', 'us-east-1', 's3', 'bucket', 'arn:aws:s3:::blr-storefront-assets-prod'),
		('blr-aws-commerce', 'prod', 'checkout', 'APPLICATION', 'checkout-api-prod', 'Checkout and payment API. Talks to the card processor over private link.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000103:service/commerce-prod/checkout-api'),
		('blr-aws-commerce', 'prod', 'checkout', 'APPLICATION', 'checkout-db-prod', 'Aurora PostgreSQL: orders in progress and processor tokens. Encrypted with checkout-kms-prod.', 'us-east-1', 'rds', 'cluster', 'arn:aws:rds:us-east-1:210000000103:cluster:checkout-prod'),
		('blr-aws-commerce', 'prod', 'checkout', 'APPLICATION', 'checkout-kms-prod', 'Customer managed KMS key for checkout data. Key rotation on.', 'us-east-1', 'kms', 'key', 'arn:aws:kms:us-east-1:210000000103:key/0b1e0000-0000-4000-a000-0000000c0001'),
		('blr-aws-commerce', 'prod', 'checkout', 'APPLICATION', 'checkout-processor-credentials-prod', 'Card processor API credentials. Rotated every 90 days.', 'us-east-1', 'secretsmanager', 'secret', 'arn:aws:secretsmanager:us-east-1:210000000103:secret:checkout/processor-AbCdEf'),
		('blr-aws-commerce', 'prod', 'order-service', 'APPLICATION', 'order-api-prod', 'Order lifecycle API.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000103:service/commerce-prod/order-api'),
		('blr-aws-commerce', 'prod', 'order-service', 'APPLICATION', 'orders-table-prod', 'Orders and their status history. Point-in-time recovery on.', 'us-east-1', 'dynamodb', 'table', 'arn:aws:dynamodb:us-east-1:210000000103:table/orders-prod'),
		('blr-aws-commerce', 'prod', 'order-service', 'APPLICATION', 'order-events-prod', 'Event bus for order events, consumed by ERP, WMS, notifications, and the data lake.', 'us-east-1', 'eventbridge', 'event-bus', 'arn:aws:events:us-east-1:210000000103:event-bus/order-events-prod'),
		('blr-aws-commerce', 'prod', 'catalog', 'APPLICATION', 'catalog-api-prod', 'Catalog, price, and promotion API.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000103:service/commerce-prod/catalog-api'),
		('blr-aws-commerce', 'prod', 'catalog', 'APPLICATION', 'catalog-search-prod', 'OpenSearch domain for product search.', 'us-east-1', 'opensearch', 'domain', 'arn:aws:es:us-east-1:210000000103:domain/catalog-search-prod'),
		('blr-aws-commerce', 'prod', 'catalog', 'APPLICATION', 'catalog-cache-prod', 'Redis cache for price lookups.', 'us-east-1', 'elasticache', 'replication-group', 'arn:aws:elasticache:us-east-1:210000000103:replicationgroup:catalog-cache-prod'),
		('blr-aws-commerce', 'prod', 'mobile-api', 'APPLICATION', 'mobile-bff-api-prod', 'API Gateway HTTP API at api.brightline.example/mobile.', 'us-east-1', 'apigateway', 'http-api', 'arn:aws:apigateway:us-east-1::/apis/blrmob0001'),
		('blr-aws-commerce', 'prod', 'mobile-api', 'APPLICATION', 'mobile-bff-prod', 'Lambda behind the mobile API.', 'us-east-1', 'lambda', 'function', 'arn:aws:lambda:us-east-1:210000000103:function:mobile-bff-prod'),
		('blr-aws-commerce', 'prod', 'loyalty', 'APPLICATION', 'loyalty-api-prod', 'Points, tiers, and offers API.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000103:service/commerce-prod/loyalty-api'),
		('blr-aws-commerce', 'prod', 'loyalty', 'APPLICATION', 'loyalty-db-prod', 'RDS PostgreSQL with member profiles and points ledger.', 'us-east-1', 'rds', 'db-instance', 'arn:aws:rds:us-east-1:210000000103:db:loyalty-prod'),
		('blr-aws-commerce', 'prod', 'customer-notify', 'APPLICATION', 'notify-dispatcher-prod', 'Lambda that turns order events into email and SMS.', 'us-east-1', 'lambda', 'function', 'arn:aws:lambda:us-east-1:210000000103:function:notify-dispatcher-prod'),
		('blr-aws-commerce', 'prod', 'customer-notify', 'APPLICATION', 'notify-email-identity-prod', 'SES sending domain mail.brightline.example (DKIM and DMARC set).', 'us-east-1', 'ses', 'identity', 'arn:aws:ses:us-east-1:210000000103:identity/mail.brightline.example'),
		('blr-aws-commerce', 'prod', 'inventory', 'APPLICATION', 'inventory-availability-prod', 'Stock by store and SKU, written by the DC1 bridge.', 'us-east-1', 'dynamodb', 'table', 'arn:aws:dynamodb:us-east-1:210000000103:table/inventory-availability-prod'),
		('blr-aws-commerce', 'prod', 'inventory', 'APPLICATION', 'inventory-ingest-prod', 'Kinesis stream that receives stock updates from DC1.', 'us-east-1', 'kinesis', 'stream', 'arn:aws:kinesis:us-east-1:210000000103:stream/inventory-ingest-prod'),
		-- blr-aws-commerce / stage (210000000102) --------------------------
		('blr-aws-commerce', 'stage', NULL, 'ENVIRONMENT', 'commerce-vpc-stage', 'Shared VPC for staging.', 'us-east-1', 'vpc', 'vpc', 'arn:aws:ec2:us-east-1:210000000102:vpc/vpc-0c0ffee000000a102'),
		('blr-aws-commerce', 'stage', NULL, 'ENVIRONMENT', 'commerce-ecs-stage', 'Shared ECS cluster for staging.', 'us-east-1', 'ecs', 'cluster', 'arn:aws:ecs:us-east-1:210000000102:cluster/commerce-stage'),
		('blr-aws-commerce', 'stage', 'storefront', 'APPLICATION', 'storefront-web-stage', 'Staging storefront at stage.brightline.example (VPN only).', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000102:service/commerce-stage/storefront-web'),
		('blr-aws-commerce', 'stage', 'checkout', 'APPLICATION', 'checkout-api-stage', 'Checkout API pointed at the processor sandbox.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000102:service/commerce-stage/checkout-api'),
		('blr-aws-commerce', 'stage', 'checkout', 'APPLICATION', 'checkout-db-stage', 'Aurora PostgreSQL with masked production data.', 'us-east-1', 'rds', 'cluster', 'arn:aws:rds:us-east-1:210000000102:cluster:checkout-stage'),
		('blr-aws-commerce', 'stage', 'order-service', 'APPLICATION', 'order-api-stage', 'Order API for staging.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000102:service/commerce-stage/order-api'),
		('blr-aws-commerce', 'stage', 'loyalty', 'APPLICATION', 'loyalty-api-stage', 'Loyalty API for staging.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000102:service/commerce-stage/loyalty-api'),
		-- blr-aws-commerce / dev (210000000101) ----------------------------
		('blr-aws-commerce', 'dev', NULL, 'ENVIRONMENT', 'commerce-vpc-dev', 'Shared VPC for development.', 'us-east-1', 'vpc', 'vpc', 'arn:aws:ec2:us-east-1:210000000101:vpc/vpc-0c0ffee000000a101'),
		('blr-aws-commerce', 'dev', NULL, 'ENVIRONMENT', 'commerce-ecs-dev', 'Shared ECS cluster for development. Scales to zero at night.', 'us-east-1', 'ecs', 'cluster', 'arn:aws:ecs:us-east-1:210000000101:cluster/commerce-dev'),
		('blr-aws-commerce', 'dev', 'storefront', 'APPLICATION', 'storefront-web-dev', 'Development storefront.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000101:service/commerce-dev/storefront-web'),
		('blr-aws-commerce', 'dev', 'checkout', 'APPLICATION', 'checkout-api-dev', 'Checkout API with a mocked processor.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000101:service/commerce-dev/checkout-api'),
		('blr-aws-commerce', 'dev', 'catalog', 'APPLICATION', 'catalog-api-dev', 'Catalog API for development.', 'us-east-1', 'ecs', 'service', 'arn:aws:ecs:us-east-1:210000000101:service/commerce-dev/catalog-api'),
		('blr-aws-commerce', 'dev', 'mobile-api', 'APPLICATION', 'mobile-bff-dev', 'Mobile backend for app beta builds.', 'us-east-1', 'lambda', 'function', 'arn:aws:lambda:us-east-1:210000000101:function:mobile-bff-dev'),
		-- blr-aws-data / prod (210000000202) -------------------------------
		('blr-aws-data', 'prod', NULL, 'ENVIRONMENT', 'data-vpc-prod', 'VPC for analytics workloads. No internet egress.', 'us-east-1', 'vpc', 'vpc', 'arn:aws:ec2:us-east-1:210000000202:vpc/vpc-0da7a000000000202'),
		('blr-aws-data', 'prod', 'data-lake', 'APPLICATION', 'datalake-raw-prod', 'Raw zone: order events, POS transactions, and ERP extracts.', 'us-east-1', 's3', 'bucket', 'arn:aws:s3:::blr-datalake-raw-prod'),
		('blr-aws-data', 'prod', 'data-lake', 'APPLICATION', 'datalake-curated-prod', 'Curated zone. Customer columns are tokenized.', 'us-east-1', 's3', 'bucket', 'arn:aws:s3:::blr-datalake-curated-prod'),
		('blr-aws-data', 'prod', 'data-lake', 'APPLICATION', 'datalake-catalog-prod', 'Glue Data Catalog database for the lake, governed by Lake Formation.', 'us-east-1', 'glue', 'database', 'arn:aws:glue:us-east-1:210000000202:database/blr_lake'),
		('blr-aws-data', 'prod', 'data-lake', 'APPLICATION', 'analytics-warehouse-prod', 'Redshift Serverless workgroup for analysts.', 'us-east-1', 'redshift-serverless', 'workgroup', 'arn:aws:redshift-serverless:us-east-1:210000000202:workgroup/analytics-prod'),
		('blr-aws-data', 'prod', 'demand-forecast', 'APPLICATION', 'demand-forecast-endpoint-prod', 'SageMaker endpoint used by the weekly replenishment job.', 'us-east-1', 'sagemaker', 'endpoint', 'arn:aws:sagemaker:us-east-1:210000000202:endpoint/demand-forecast-prod'),
		('blr-aws-data', 'prod', 'demand-forecast', 'APPLICATION', 'demand-forecast-weekly-prod', 'Step Functions workflow: retrain Sundays, score Mondays.', 'us-east-1', 'stepfunctions', 'state-machine', 'arn:aws:states:us-east-1:210000000202:stateMachine:demand-forecast-weekly'),
		('blr-aws-data', 'prod', 'exec-dashboards', 'APPLICATION', 'exec-sales-dashboard', 'QuickSight dashboard for daily sales and margin.', 'us-east-1', 'quicksight', 'dashboard', 'arn:aws:quicksight:us-east-1:210000000202:dashboard/exec-daily-sales'),
		-- blr-aws-data / dev (210000000201) --------------------------------
		('blr-aws-data', 'dev', 'data-lake', 'APPLICATION', 'datalake-dev', 'Development lake with synthetic data only.', 'us-east-1', 's3', 'bucket', 'arn:aws:s3:::blr-datalake-dev'),
		('blr-aws-data', 'dev', 'demand-forecast', 'APPLICATION', 'demand-forecast-studio-dev', 'SageMaker Studio domain for data scientists.', 'us-east-1', 'sagemaker', 'domain', 'arn:aws:sagemaker:us-east-1:210000000201:domain/d-blrforecastdev'),
		-- blr-aws-security ---------------------------------------------------
		('blr-aws-security', 'security-tooling', NULL, 'ENVIRONMENT', 'org-guardduty', 'GuardDuty delegated administrator for every Brightline AWS account.', 'us-east-1', 'guardduty', 'detector', 'arn:aws:guardduty:us-east-1:210000000301:detector/blrorgdetector01'),
		('blr-aws-security', 'security-tooling', NULL, 'ENVIRONMENT', 'org-security-hub', 'Security Hub aggregator with the AWS Foundational and CIS standards.', 'us-east-1', 'securityhub', 'hub', 'arn:aws:securityhub:us-east-1:210000000301:hub/default'),
		('blr-aws-security', 'security-tooling', NULL, 'ENVIRONMENT', 'org-access-analyzer', 'IAM Access Analyzer for the whole organization.', 'us-east-1', 'access-analyzer', 'analyzer', 'arn:aws:access-analyzer:us-east-1:210000000301:analyzer/blr-org'),
		('blr-aws-security', 'log-archive', NULL, 'ENVIRONMENT', 'org-cloudtrail-logs', 'Organization CloudTrail logs. Object Lock, 7-year retention.', 'us-east-1', 's3', 'bucket', 'arn:aws:s3:::blr-org-cloudtrail-logs'),
		('blr-aws-security', 'log-archive', NULL, 'ENVIRONMENT', 'org-config-logs', 'AWS Config snapshots and history from every account.', 'us-east-1', 's3', 'bucket', 'arn:aws:s3:::blr-org-config-logs'),
		-- blr-azure-corp / prod ----------------------------------------------
		('blr-azure-corp', 'prod', NULL, 'ENVIRONMENT', 'vnet-corp-prod-eus2', 'Hub virtual network, peered to DC1 over ExpressRoute.', 'eastus2', 'virtual-network', 'vnet', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-network-prod/providers/Microsoft.Network/virtualNetworks/vnet-corp-prod-eus2'),
		('blr-azure-corp', 'prod', NULL, 'ENVIRONMENT', 'afw-corp-prod-eus2', 'Azure Firewall for all outbound traffic from the corporate subscriptions.', 'eastus2', 'azure-firewall', 'firewall', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-network-prod/providers/Microsoft.Network/azureFirewalls/afw-corp-prod-eus2'),
		('blr-azure-corp', 'prod', NULL, 'ENVIRONMENT', 'log-corp-prod-eus2', 'Log Analytics workspace; forwards to Datadog and Sentinel.', 'eastus2', 'log-analytics', 'workspace', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-monitor-prod/providers/Microsoft.OperationalInsights/workspaces/log-corp-prod-eus2'),
		('blr-azure-corp', 'prod', 'entra-id', 'APPLICATION', 'brightline.example tenant', 'Entra ID tenant: about 9,000 users, Conditional Access, MFA required.', 'global', 'entra-id', 'tenant', '/tenants/6b1e0000-0000-4000-a000-0000000e1d01'),
		('blr-azure-corp', 'prod', 'hr-portal', 'APPLICATION', 'app-hrportal-prod', 'App Service web app at me.brightline.example.', 'eastus2', 'app-service', 'web-app', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-hrportal-prod/providers/Microsoft.Web/sites/app-hrportal-prod'),
		('blr-azure-corp', 'prod', 'hr-portal', 'APPLICATION', 'sqldb-hrportal-prod', 'Azure SQL database caching Workday data. Transparent data encryption on.', 'eastus2', 'sql-database', 'database', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-hrportal-prod/providers/Microsoft.Sql/servers/sql-hrportal-prod/databases/sqldb-hrportal-prod'),
		('blr-azure-corp', 'prod', 'hr-portal', 'APPLICATION', 'kv-hrportal-prod', 'Key Vault holding the Workday integration credentials.', 'eastus2', 'key-vault', 'vault', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-hrportal-prod/providers/Microsoft.KeyVault/vaults/kv-hrportal-prod'),
		('blr-azure-corp', 'prod', 'intranet', 'APPLICATION', 'app-intranet-prod', 'App Service web app at lamp.brightline.example.', 'eastus2', 'app-service', 'web-app', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-intranet-prod/providers/Microsoft.Web/sites/app-intranet-prod'),
		('blr-azure-corp', 'prod', 'virtual-desktop', 'APPLICATION', 'hp-customercare-prod', 'Azure Virtual Desktop host pool for 250 care agents.', 'eastus2', 'virtual-desktop', 'host-pool', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-avd-prod/providers/Microsoft.DesktopVirtualization/hostPools/hp-customercare-prod'),
		('blr-azure-corp', 'prod', 'virtual-desktop', 'APPLICATION', 'hp-contractors-prod', 'Host pool for contractors. Clipboard and drive redirection off.', 'eastus2', 'virtual-desktop', 'host-pool', '/subscriptions/6b1e0000-0000-4000-a000-00000000c102/resourceGroups/rg-avd-prod/providers/Microsoft.DesktopVirtualization/hostPools/hp-contractors-prod'),
		-- blr-azure-corp / dev -----------------------------------------------
		('blr-azure-corp', 'dev', NULL, 'ENVIRONMENT', 'vnet-corp-dev-eus2', 'Development virtual network.', 'eastus2', 'virtual-network', 'vnet', '/subscriptions/6b1e0000-0000-4000-a000-00000000c101/resourceGroups/rg-network-dev/providers/Microsoft.Network/virtualNetworks/vnet-corp-dev-eus2'),
		('blr-azure-corp', 'dev', 'hr-portal', 'APPLICATION', 'app-hrportal-dev', 'Development HR portal, connected to the Workday sandbox.', 'eastus2', 'app-service', 'web-app', '/subscriptions/6b1e0000-0000-4000-a000-00000000c101/resourceGroups/rg-hrportal-dev/providers/Microsoft.Web/sites/app-hrportal-dev'),
		('blr-azure-corp', 'dev', 'intranet', 'APPLICATION', 'app-intranet-dev', 'Development intranet.', 'eastus2', 'app-service', 'web-app', '/subscriptions/6b1e0000-0000-4000-a000-00000000c101/resourceGroups/rg-intranet-dev/providers/Microsoft.Web/sites/app-intranet-dev'),
		-- blr-azure-stores / prod --------------------------------------------
		('blr-azure-stores', 'prod', NULL, 'ENVIRONMENT', 'vnet-stores-prod-cus', 'Virtual network that store SD-WAN tunnels land in.', 'centralus', 'virtual-network', 'vnet', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-network-prod/providers/Microsoft.Network/virtualNetworks/vnet-stores-prod-cus'),
		('blr-azure-stores', 'prod', NULL, 'ENVIRONMENT', 'vpngw-stores-prod-cus', 'VPN gateway terminating the store SD-WAN.', 'centralus', 'vpn-gateway', 'gateway', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-network-prod/providers/Microsoft.Network/virtualNetworkGateways/vpngw-stores-prod-cus'),
		('blr-azure-stores', 'prod', 'pos-backend', 'APPLICATION', 'aks-pos-prod', 'AKS cluster running the POS services. Isolated network segment for PCI.', 'centralus', 'aks', 'cluster', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-pos-prod/providers/Microsoft.ContainerService/managedClusters/aks-pos-prod'),
		('blr-azure-stores', 'prod', 'pos-backend', 'APPLICATION', 'sqldb-pos-prod', 'Azure SQL database for register transactions and tenders.', 'centralus', 'sql-database', 'database', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-pos-prod/providers/Microsoft.Sql/servers/sql-pos-prod/databases/sqldb-pos-prod'),
		('blr-azure-stores', 'prod', 'pos-backend', 'APPLICATION', 'evh-pos-transactions-prod', 'Event Hubs namespace streaming register transactions to the data lake.', 'centralus', 'event-hubs', 'namespace', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-pos-prod/providers/Microsoft.EventHub/namespaces/evh-pos-transactions-prod'),
		('blr-azure-stores', 'prod', 'pos-backend', 'APPLICATION', 'kv-pos-prod', 'Key Vault for POS signing keys and processor credentials.', 'centralus', 'key-vault', 'vault', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-pos-prod/providers/Microsoft.KeyVault/vaults/kv-pos-prod'),
		('blr-azure-stores', 'prod', 'store-ops', 'APPLICATION', 'app-storeops-prod', 'App Service web app at storeops.brightline.example.', 'centralus', 'app-service', 'web-app', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-storeops-prod/providers/Microsoft.Web/sites/app-storeops-prod'),
		('blr-azure-stores', 'prod', 'store-ops', 'APPLICATION', 'cosmos-storeops-prod', 'Cosmos DB for schedules and task lists.', 'centralus', 'cosmos-db', 'account', '/subscriptions/6b1e0000-0000-4000-a000-00000000a102/resourceGroups/rg-storeops-prod/providers/Microsoft.DocumentDB/databaseAccounts/cosmos-storeops-prod'),
		-- blr-azure-stores / test --------------------------------------------
		('blr-azure-stores', 'test', 'pos-backend', 'APPLICATION', 'aks-pos-test', 'AKS cluster for POS testing with the lab registers in store 999.', 'centralus', 'aks', 'cluster', '/subscriptions/6b1e0000-0000-4000-a000-00000000a101/resourceGroups/rg-pos-test/providers/Microsoft.ContainerService/managedClusters/aks-pos-test'),
		('blr-azure-stores', 'test', 'pos-backend', 'APPLICATION', 'sqldb-pos-test', 'Azure SQL database for POS testing.', 'centralus', 'sql-database', 'database', '/subscriptions/6b1e0000-0000-4000-a000-00000000a101/resourceGroups/rg-pos-test/providers/Microsoft.Sql/servers/sql-pos-test/databases/sqldb-pos-test'),
		('blr-azure-stores', 'test', 'store-ops', 'APPLICATION', 'app-storeops-test', 'Store ops portal for testing.', 'centralus', 'app-service', 'web-app', '/subscriptions/6b1e0000-0000-4000-a000-00000000a101/resourceGroups/rg-storeops-test/providers/Microsoft.Web/sites/app-storeops-test'),
		-- blr-onprem-dc1 / prod ----------------------------------------------
		('blr-onprem-dc1', 'prod', NULL, 'ENVIRONMENT', 'pa-dc1-edge', 'Palo Alto firewall pair at the DC1 edge.', 'dc1-columbus', 'palo-alto', 'firewall', 'pa-dc1-edge.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', NULL, 'ENVIRONMENT', 'f5-dc1-lb', 'F5 load balancer pair for ERP and WMS.', 'dc1-columbus', 'f5', 'load-balancer', 'f5-dc1-lb.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', NULL, 'ENVIRONMENT', 'dc1-ad01', 'Active Directory domain controller; source for Entra Connect sync.', 'dc1-columbus', 'active-directory', 'domain-controller', 'dc1-ad01.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', NULL, 'ENVIRONMENT', 'dc1-backup', 'Backup cluster; nightly copies replicate to DC2.', 'dc1-columbus', 'backup', 'cluster', 'dc1-backup.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', 'erp', 'APPLICATION', 'sap-s4-app01', 'SAP S/4HANA application server 1 of 2.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-10231'),
		('blr-onprem-dc1', 'prod', 'erp', 'APPLICATION', 'sap-s4-app02', 'SAP S/4HANA application server 2 of 2.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-10232'),
		('blr-onprem-dc1', 'prod', 'erp', 'APPLICATION', 'sap-hana-db01', 'HANA primary database on bare metal. System replication to DC2.', 'dc1-columbus', 'sap-hana', 'database', 'sap-hana-db01.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', 'wms', 'APPLICATION', 'wms-app01', 'WMS application server.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-10410'),
		('blr-onprem-dc1', 'prod', 'wms', 'APPLICATION', 'wms-db01', 'Oracle database for the WMS. Data Guard standby in DC2.', 'dc1-columbus', 'oracle', 'database', 'wms-db01.corp.brightline.example'),
		('blr-onprem-dc1', 'prod', 'inventory', 'APPLICATION', 'inventory-bridge01', 'Streams WMS stock changes to the inventory-ingest-prod Kinesis stream in AWS.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-10455'),
		('blr-onprem-dc1', 'prod', 'file-shares', 'APPLICATION', 'corp_dept_shares', 'NetApp volume behind \\files.corp.brightline.example, 38 TB.', 'dc1-columbus', 'netapp', 'volume', 'netapp-dc1-01:/vol/corp_dept_shares'),
		('blr-onprem-dc1', 'prod', 'legacy-ecom', 'APPLICATION', 'ecom-legacy-db01', 'MySQL server of the retired storefront, kept read-only for order history until March 2027.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-09012'),
		-- blr-onprem-dc1 / test ----------------------------------------------
		('blr-onprem-dc1', 'test', 'erp', 'APPLICATION', 'sap-s4-qa01', 'SAP quality assurance system, refreshed from production each quarter.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-20231'),
		('blr-onprem-dc1', 'test', 'wms', 'APPLICATION', 'wms-test01', 'WMS test server.', 'dc1-columbus', 'vmware', 'vm', 'vm-dc1-20410'),
		-- blr-onprem-dc2 / dr ------------------------------------------------
		('blr-onprem-dc2', 'dr', NULL, 'ENVIRONMENT', 'pa-dc2-edge', 'Palo Alto firewall at the DC2 edge.', 'dc2-indianapolis', 'palo-alto', 'firewall', 'pa-dc2-edge.corp.brightline.example'),
		('blr-onprem-dc2', 'dr', NULL, 'ENVIRONMENT', 'dc2-backup', 'Backup replica target for DC1.', 'dc2-indianapolis', 'backup', 'cluster', 'dc2-backup.corp.brightline.example'),
		('blr-onprem-dc2', 'dr', 'erp', 'APPLICATION', 'sap-hana-db-dr01', 'HANA secondary (system replication). Promote using the ERP runbook.', 'dc2-indianapolis', 'sap-hana', 'database', 'sap-hana-db-dr01.corp.brightline.example'),
		('blr-onprem-dc2', 'dr', 'erp', 'APPLICATION', 'sap-s4-app-dr01', 'Standby SAP application server, powered off until failover.', 'dc2-indianapolis', 'vmware', 'vm', 'vm-dc2-10231'),
		('blr-onprem-dc2', 'dr', 'wms', 'APPLICATION', 'wms-db-dr01', 'Oracle Data Guard standby for the WMS.', 'dc2-indianapolis', 'oracle', 'database', 'wms-db-dr01.corp.brightline.example'),
		('blr-onprem-dc2', 'dr', 'file-shares', 'APPLICATION', 'corp_dept_shares_dr', 'SnapMirror copy of the department shares.', 'dc2-indianapolis', 'netapp', 'volume', 'netapp-dc2-01:/vol/corp_dept_shares_dr'),
		-- blr-saas / prod ----------------------------------------------------
		('blr-saas', 'github-prod', 'github', 'APPLICATION', 'brightline-example', 'GitHub organization: 420 seats, Advanced Security on, SSO through Entra ID.', 'us', 'github', 'organization', 'https://github.com/brightline-example'),
		('blr-saas', 'slack-prod', 'slack', 'APPLICATION', 'brightline-enterprise', 'Slack Enterprise Grid org, 9,000 members, SSO through Entra ID.', 'us', 'slack', 'enterprise-org', 'https://brightline.enterprise.slack.com'),
		('blr-saas', 'atlassian-prod', 'atlassian', 'APPLICATION', 'jira-brightline', 'Jira Software and Jira Product Discovery.', 'us', 'jira', 'site', 'https://brightline-example.atlassian.net/jira'),
		('blr-saas', 'atlassian-prod', 'atlassian', 'APPLICATION', 'confluence-brightline', 'Confluence: team spaces, project charters, and runbooks.', 'us', 'confluence', 'site', 'https://brightline-example.atlassian.net/wiki'),
		('blr-saas', 'servicenow-prod', 'servicenow', 'APPLICATION', 'servicenow-prod', 'Production ServiceNow instance: incidents, requests, and the change advisory board.', 'us', 'servicenow', 'instance', 'https://brightline.service-now.example'),
		('blr-saas', 'salesforce-prod', 'salesforce', 'APPLICATION', 'salesforce-prod', 'Service Cloud production org: cases, chat, and Omni-Channel routing.', 'us', 'salesforce', 'org', 'https://brightline.my.salesforce.example'),
		('blr-saas', 'workday-prod', 'workday', 'APPLICATION', 'workday-prod', 'Workday production tenant: HCM, payroll, and benefits.', 'us', 'workday', 'tenant', 'https://wd5.myworkday.example/brightline'),
		('blr-saas', 'm365-prod', 'microsoft-365', 'APPLICATION', 'm365-tenant', 'Microsoft 365 tenant (Exchange Online, Teams, OneDrive). Same tenant as Entra ID.', 'us', 'microsoft-365', 'tenant', 'brightline.onmicrosoft.example'),
		('blr-saas', 'datadog-prod', 'datadog', 'APPLICATION', 'datadog-us5', 'Datadog org on the US5 site: agents on AWS, Azure, and DC1 hosts.', 'us', 'datadog', 'organization', 'https://brightline.us5.datadoghq.example'),
		('blr-saas', 'pagerduty-prod', 'pagerduty', 'APPLICATION', 'pagerduty-brightline', 'PagerDuty account: 38 services and 12 on-call schedules.', 'us', 'pagerduty', 'account', 'https://brightline.pagerduty.example'),
		('blr-saas', 'crowdstrike-prod', 'crowdstrike', 'APPLICATION', 'falcon-us2', 'Falcon tenant: about 11,000 sensors on laptops, servers, and registers.', 'us', 'crowdstrike', 'tenant', 'https://falcon.us-2.crowdstrike.example'),
		-- blr-saas: vendor sandboxes -----------------------------------------
		('blr-saas', 'servicenow-dev', 'servicenow', 'APPLICATION', 'servicenow-dev', 'ServiceNow sub-production instance for workflow development.', 'us', 'servicenow', 'instance', 'https://brightlinedev.service-now.example'),
		('blr-saas', 'salesforce-uat', 'salesforce', 'APPLICATION', 'salesforce-uat', 'Salesforce full-copy sandbox for user acceptance testing.', 'us', 'salesforce', 'sandbox', 'https://brightline--uat.sandbox.my.salesforce.example'),
		('blr-saas', 'workday-impl', 'workday', 'APPLICATION', 'workday-impl', 'Workday implementation tenant, refreshed before each release.', 'us', 'workday', 'tenant', 'https://wd5-impl.myworkday.example/brightline')
) AS v (
	landscape_name,
	environment_name,
	app_alias,
	resource_scope,
	name,
	description,
	region,
	service,
	resource_type,
	provider_resource_id
)
JOIN argus.landscape l ON l.name = v.landscape_name
JOIN argus.landscape_environment e
	ON e.landscape_id = l.id
	AND e.environment_name = v.environment_name
LEFT JOIN argus.application a ON a.app_alias = v.app_alias
WHERE NOT EXISTS (
	SELECT 1
	FROM argus.resource r
	WHERE r.landscape_environment_id = e.id
		AND r.provider_resource_id = v.provider_resource_id
);

-- A decommissioned server: already soft-deleted, shown with "include inactive".
INSERT INTO argus.resource (
	landscape_id,
	landscape_environment_id,
	application_id,
	resource_scope,
	name,
	description,
	region,
	service,
	resource_type,
	provider_resource_id,
	is_active,
	created_by,
	deleted_by
)
SELECT
	l.id,
	e.id,
	a.id,
	'APPLICATION',
	'ecom-legacy-web01',
	'Web server of the retired storefront. Powered off and removed in April 2026.',
	'dc1-columbus',
	'vmware',
	'vm',
	'vm-dc1-09011',
	false,
	'seed',
	'seed'
FROM argus.landscape l
JOIN argus.landscape_environment e
	ON e.landscape_id = l.id
	AND e.environment_name = 'prod'
JOIN argus.application a ON a.app_alias = 'legacy-ecom'
WHERE l.name = 'blr-onprem-dc1'
	AND NOT EXISTS (
		SELECT 1
		FROM argus.resource r
		WHERE r.landscape_environment_id = e.id
			AND r.provider_resource_id = 'vm-dc1-09011'
	);
