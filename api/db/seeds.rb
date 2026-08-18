# frozen_string_literal: true

# Seeds for local development and testing.
# Safe to re-run — all operations are idempotent.
#
# Usage:
#   bundle exec rails db:seed
#
# After seeding, use the Rails console to mint a JWT for testing:
#   bundle exec rails console
#   > token = JsonWebToken.encode({ user_id: 1, role: 'admin', scheme: 'test-corp' })
#   > puts token

puts "== Seeding AI Interview development data =="

# ── Organization ─────────────────────────────────────────────────────────────
#
# We write directly to public.organizations (shared with rakamin-api).
# We use raw SQL so we don't have to mirror all of rakamin-api's validations
# and callbacks in our read-only Organization model.
#
# Columns required by the rakamin-api schema:
#   name        — display name
#   scheme      — used as the Apartment schema name AND as the JWT `scheme` claim
#   identifier  — URL-safe slug (lowercase, min 3 chars)
#   host        — primary host for HostService resolution
#   alias_hosts — additional hosts (postgres array)
#   config      — JSONB config blob (Configurable concern)
#
# id = 0 is reserved in rakamin-api as the "default" org — do not use it here.

TEST_ORG = {
  name:       "Test Corp",
  scheme:     "test-corp",
  identifier: "test-corp",
  host:       "localhost"
}.freeze

ActiveRecord::Base.connection.execute(<<~SQL)
  CREATE TABLE IF NOT EXISTS public.organizations (
    id          BIGSERIAL PRIMARY KEY,
    name        VARCHAR(255) NOT NULL,
    scheme      VARCHAR(255) NOT NULL,
    identifier  VARCHAR(255) NOT NULL,
    host        VARCHAR(255) NOT NULL,
    alias_hosts VARCHAR[] NOT NULL DEFAULT '{}',
    config      JSONB NOT NULL DEFAULT '{}',
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );
SQL

existing = ActiveRecord::Base.connection.select_one(
  "SELECT id, name, scheme FROM public.organizations WHERE scheme = '#{TEST_ORG[:scheme]}' LIMIT 1"
)

if existing
  puts "  Organization already exists: id=#{existing['id']} scheme=#{existing['scheme']} (skipped)"
else
  result = ActiveRecord::Base.connection.select_one(<<~SQL)
    INSERT INTO public.organizations
      (name, scheme, identifier, host, alias_hosts, config, created_at, updated_at)
    VALUES
      (
        '#{TEST_ORG[:name]}',
        '#{TEST_ORG[:scheme]}',
        '#{TEST_ORG[:identifier]}',
        '#{TEST_ORG[:host]}',
        '{}',
        '{}',
        NOW(),
        NOW()
      )
    RETURNING id, name, scheme;
  SQL

  puts "  Created organization: id=#{result['id']} scheme=#{result['scheme']}"
end

# ── B7 Skill Taxonomy (22 pilot skills) ──────────────────────────────────────

B7_SKILLS = [
  # ── Engineering ──────────────────────────────────────────────────────────────
  {
    skill_id:     "SK-ENG-001",
    skill_label:  "React / Frontend Development Core",
    category:     "engineering",
    scope_include: "Component design, state management (Redux/Context), hooks, performance optimization, code splitting, testing (Jest/RTL)",
    scope_exclude: "Backend APIs, mobile (React Native), non-React frameworks",
    l1_anchor: "Implements components from specs with close review. Understands JSX and basic hooks (useState, useEffect).",
    l2_anchor: "Builds routine features independently. Uses Context or Redux for shared state. Writes basic unit tests.",
    l3_anchor: "Designs and builds complex features end-to-end. Optimizes rendering (memoization, code splitting). Owns test strategy for their area.",
    l4_anchor: "Defines frontend standards for the team. Leads architecture decisions (state strategy, folder structure, build pipeline).",
    l5_anchor: "Defines frontend architecture strategy for the org. Drives cross-team adoption of patterns. Innovates on DX and performance at scale."
  },
  {
    skill_id:     "SK-ENG-002",
    skill_label:  "Node.js / Backend Development",
    category:     "engineering",
    scope_include: "REST API design, Express/Fastify, async patterns, middleware, error handling, background jobs",
    scope_exclude: "Frontend, mobile, non-Node runtimes (Ruby, Python)",
    l1_anchor: "Implements endpoints from spec with guidance. Understands request/response cycle and basic async (async/await).",
    l2_anchor: "Builds CRUD APIs independently. Handles validation, error middleware, and basic auth patterns.",
    l3_anchor: "Designs service boundaries and data flow. Implements background jobs, caching strategies, and structured logging.",
    l4_anchor: "Defines API standards across services. Leads decisions on runtime patterns, observability, and service resilience.",
    l5_anchor: "Owns backend platform strategy. Drives decisions on runtime selection, distributed system patterns, and org-wide reliability targets."
  },
  {
    skill_id:     "SK-ENG-003",
    skill_label:  "System Design & Architecture",
    category:     "engineering",
    scope_include: "Distributed systems, scalability, trade-off analysis, component boundaries, data flow, reliability patterns",
    scope_exclude: "Low-level hardware, network infrastructure design",
    l1_anchor: "Understands basic client-server model. Can explain what a database, API, and frontend are and how they connect.",
    l2_anchor: "Designs simple systems (single service + DB). Identifies obvious bottlenecks and applies common patterns (caching, queues).",
    l3_anchor: "Designs multi-service systems with clear trade-offs. Considers failure modes, scaling strategies, and data consistency.",
    l4_anchor: "Leads architecture decisions for complex systems. Defines standards for reliability, observability, and inter-service communication.",
    l5_anchor: "Shapes org-wide technical architecture. Evaluates build vs. buy, platform choices, and long-term scalability bets."
  },
  {
    skill_id:     "SK-ENG-004",
    skill_label:  "Database Design & SQL",
    category:     "engineering",
    scope_include: "Schema design, normalization, indexing, query optimization, migrations, transactions, PostgreSQL/MySQL",
    scope_exclude: "NoSQL (covered separately), data warehousing, BI tools",
    l1_anchor: "Writes basic SELECT queries. Understands tables, columns, and primary keys.",
    l2_anchor: "Writes JOINs and aggregations. Designs simple schemas with foreign keys. Runs migrations safely.",
    l3_anchor: "Optimizes slow queries (EXPLAIN, indexing). Designs schemas for performance and correctness. Handles transactions and locking.",
    l4_anchor: "Defines DB standards for the team. Reviews schema changes for production impact. Leads partitioning and replication decisions.",
    l5_anchor: "Owns database strategy at org level. Evaluates DB technology choices, sets reliability and scaling targets, guides DBA practice."
  },
  {
    skill_id:     "SK-ENG-005",
    skill_label:  "RESTful API Design",
    category:     "engineering",
    scope_include: "Resource modeling, HTTP semantics, versioning, auth patterns, pagination, error contracts, OpenAPI/Swagger",
    scope_exclude: "GraphQL, gRPC, frontend consumption",
    l1_anchor: "Implements endpoints following an existing spec. Understands HTTP methods and status codes.",
    l2_anchor: "Designs simple CRUD APIs. Applies REST conventions (nouns, status codes, auth headers). Documents with OpenAPI.",
    l3_anchor: "Designs APIs with clear versioning, pagination, and error contracts. Balances flexibility and backward compatibility.",
    l4_anchor: "Defines API standards across teams. Reviews contracts for consistency and breaking-change risk.",
    l5_anchor: "Drives API platform strategy. Establishes org-wide contracts, deprecation policies, and developer experience standards."
  },
  {
    skill_id:     "SK-ENG-006",
    skill_label:  "Testing & Quality Assurance",
    category:     "engineering",
    scope_include: "Unit tests, integration tests, E2E tests, TDD, test strategy, CI test pipelines, test coverage",
    scope_exclude: "Manual QA processes, load testing (covered in performance), security testing",
    l1_anchor: "Writes basic unit tests with guidance. Understands what a test is and why it matters.",
    l2_anchor: "Writes unit and integration tests independently. Maintains test coverage for own code. Fixes flaky tests.",
    l3_anchor: "Defines test strategy for a feature area. Writes E2E tests. Improves CI pipeline reliability. Advocates for test quality in reviews.",
    l4_anchor: "Defines testing standards for the team. Leads adoption of testing practices (TDD, contract testing). Manages coverage targets.",
    l5_anchor: "Owns quality engineering strategy. Drives org-wide shift in testing culture and tooling investment."
  },
  {
    skill_id:     "SK-ENG-007",
    skill_label:  "DevOps & CI/CD",
    category:     "engineering",
    scope_include: "CI/CD pipelines, Docker, deployment automation, environment management, monitoring basics, incident response",
    scope_exclude: "Cloud infrastructure provisioning (SK-ENG-008), security hardening",
    l1_anchor: "Understands what CI/CD does. Can read a pipeline config and debug a failed build with guidance.",
    l2_anchor: "Maintains and extends existing pipelines. Dockerizes services. Deploys to staging/production following runbooks.",
    l3_anchor: "Designs CI/CD pipelines from scratch. Implements blue/green or canary deployments. Defines rollback procedures.",
    l4_anchor: "Leads DevOps standards for the team. Improves deployment frequency and MTTR. Drives shift-left on reliability.",
    l5_anchor: "Owns deployment platform strategy. Sets org-wide targets for deploy frequency, lead time, and change failure rate (DORA metrics)."
  },
  {
    skill_id:     "SK-ENG-008",
    skill_label:  "Cloud Infrastructure (AWS / GCP / Azure)",
    category:     "engineering",
    scope_include: "Compute (EC2/GCE/VMs), managed services (RDS, S3, Pub/Sub), IaC (Terraform/CDK), networking basics, cost management",
    scope_exclude: "On-premise infrastructure, specialized ML platforms",
    l1_anchor: "Uses cloud console to view resources. Understands what a VM, object storage, and managed DB are.",
    l2_anchor: "Provisions and configures basic cloud resources. Uses IaC templates written by others. Monitors costs and alerts.",
    l3_anchor: "Designs cloud architectures for reliability and cost-efficiency. Writes IaC modules. Leads incident response for cloud services.",
    l4_anchor: "Defines cloud standards for the team. Reviews architecture for security and cost. Drives FinOps practices.",
    l5_anchor: "Owns cloud platform strategy. Evaluates multi-cloud trade-offs. Sets org-level reliability, security, and cost targets."
  },
  {
    skill_id:     "SK-ENG-009",
    skill_label:  "TypeScript & Type Systems",
    category:     "engineering",
    scope_include: "Static typing, generics, utility types, type narrowing, TypeScript config, type-safe API contracts",
    scope_exclude: "JavaScript fundamentals, other typed languages",
    l1_anchor: "Adds basic type annotations with guidance. Understands the difference between typed and untyped code.",
    l2_anchor: "Types own code consistently. Uses interfaces, enums, and basic generics. Fixes type errors independently.",
    l3_anchor: "Designs type-safe abstractions (generics, mapped types, conditional types). Improves type coverage across a codebase.",
    l4_anchor: "Defines typing standards for the team. Reviews PRs for type safety. Leads migration from JS to TS.",
    l5_anchor: "Shapes type system strategy at org level. Drives adoption, tooling investment, and cross-team type contract standards."
  },
  {
    skill_id:     "SK-ENG-010",
    skill_label:  "Security Engineering",
    category:     "engineering",
    scope_include: "OWASP Top 10, auth/authz patterns, secret management, dependency scanning, secure code review",
    scope_exclude: "Penetration testing, network security, physical security",
    l1_anchor: "Aware of common vulnerabilities (XSS, SQL injection). Follows secure coding guidelines with oversight.",
    l2_anchor: "Applies secure defaults independently (input validation, parameterized queries, secret management). Participates in security reviews.",
    l3_anchor: "Leads security reviews for a feature area. Designs auth/authz patterns. Identifies and mitigates OWASP Top 10 risks proactively.",
    l4_anchor: "Defines security standards for the team. Drives secure SDLC adoption. Responds to and leads post-mortems on security incidents.",
    l5_anchor: "Owns security strategy at org level. Drives threat modeling, compliance readiness, and security culture across engineering."
  },

  # ── Soft Skills ───────────────────────────────────────────────────────────────
  {
    skill_id:     "SK-SOFT-001",
    skill_label:  "Communication",
    category:     "soft_skills",
    scope_include: "Clear technical explanation, stakeholder alignment, async written communication, cross-team alignment, presentation",
    scope_exclude: "Public speaking (standalone), marketing communication",
    l1_anchor: "Communicates only when asked. Relies on manager to translate technical work to others.",
    l2_anchor: "Communicates clearly within the team. Writes adequate tickets and docs. Updates stakeholders reactively.",
    l3_anchor: "Communicates proactively across teams. Adapts message to audience (technical vs. non-technical). Facilitates meetings effectively.",
    l4_anchor: "Drives alignment across multiple stakeholders. Resolves miscommunication across teams. Models clear communication for others.",
    l5_anchor: "Shapes communication culture at org level. Influences executives and external stakeholders. Defines async communication norms."
  },
  {
    skill_id:     "SK-SOFT-002",
    skill_label:  "Problem Solving & Analytical Thinking",
    category:     "soft_skills",
    scope_include: "Root cause analysis, breaking down ambiguous problems, hypothesis-driven thinking, trade-off evaluation",
    scope_exclude: "Domain-specific technical problem solving (covered by engineering skills)",
    l1_anchor: "Solves well-defined problems with clear guidance. Struggles with ambiguity.",
    l2_anchor: "Breaks down defined problems independently. Identifies root causes for familiar issues. Asks good clarifying questions.",
    l3_anchor: "Navigates ambiguous problems. Forms and tests hypotheses. Evaluates trade-offs with data. Solves novel problems end-to-end.",
    l4_anchor: "Frames complex, multi-dimensional problems for the team. Teaches structured problem-solving approaches.",
    l5_anchor: "Applies first-principles thinking to org-level challenges. Shapes how the org approaches hard, undefined problems."
  },
  {
    skill_id:     "SK-SOFT-003",
    skill_label:  "Collaboration & Teamwork",
    category:     "soft_skills",
    scope_include: "Working with peers, cross-functional collaboration, giving/receiving feedback, pair programming, shared ownership",
    scope_exclude: "Leadership/management (SK-SOFT-004), conflict resolution (SK-SOFT-007)",
    l1_anchor: "Completes assigned work. Participates when asked. Needs prompting to collaborate.",
    l2_anchor: "Collaborates reliably within the team. Gives and receives feedback constructively. Proactively asks for help.",
    l3_anchor: "Actively builds cross-functional relationships. Unblocks others. Takes shared ownership of team outcomes beyond own tasks.",
    l4_anchor: "Elevates team collaboration. Creates rituals and structures that improve how the team works together.",
    l5_anchor: "Shapes collaboration culture across the org. Drives cross-team initiatives. Models and teaches high-trust collaboration."
  },
  {
    skill_id:     "SK-SOFT-004",
    skill_label:  "Leadership & Ownership",
    category:     "soft_skills",
    scope_include: "Taking initiative, driving outcomes without authority, accountability, decision-making, inspiring others",
    scope_exclude: "People management, formal authority",
    l1_anchor: "Executes tasks assigned. Escalates blockers rather than resolving them. Ownership is limited to own output.",
    l2_anchor: "Takes ownership of own tasks end-to-end. Raises issues proactively. Shows initiative on small improvements.",
    l3_anchor: "Drives outcomes for a feature or project without being told. Makes decisions within scope. Holds self and peers accountable.",
    l4_anchor: "Leads multi-person efforts. Inspires ownership in others. Makes hard calls and owns outcomes when things go wrong.",
    l5_anchor: "Drives org-level initiatives. Shapes culture of ownership. Leads through influence across the org."
  },
  {
    skill_id:     "SK-SOFT-005",
    skill_label:  "Adaptability & Learning Agility",
    category:     "soft_skills",
    scope_include: "Picking up new skills, handling change, recovering from failure, intellectual curiosity, growth mindset",
    scope_exclude: "Technical upskilling in a specific domain (covered by engineering skills)",
    l1_anchor: "Learns within a familiar context. Needs significant support when requirements or tools change.",
    l2_anchor: "Adapts to changing requirements with some support. Learns new tools or patterns within a project.",
    l3_anchor: "Picks up unfamiliar domains quickly and independently. Thrives in ambiguity. Iterates fast from failure.",
    l4_anchor: "Leads the team through major changes (tech pivots, reorgs). Models learning agility for others.",
    l5_anchor: "Shapes org's learning culture. Drives continuous adaptation to market and technology shifts at a strategic level."
  },
  {
    skill_id:     "SK-SOFT-006",
    skill_label:  "Time Management & Prioritization",
    category:     "soft_skills",
    scope_include: "Managing own workload, prioritizing under constraints, estimating effort, handling competing demands",
    scope_exclude: "Project management tooling, team-level planning (SK-PM-002)",
    l1_anchor: "Needs manager to prioritize work. Often misses estimates or context-switches poorly.",
    l2_anchor: "Manages own task list. Meets most deadlines. Flags conflicts early. Improves estimates over time.",
    l3_anchor: "Prioritizes effectively under competing demands. Makes explicit trade-offs. Protects time for high-impact work.",
    l4_anchor: "Helps team prioritize. Eliminates low-value work. Designs processes that improve team throughput.",
    l5_anchor: "Shapes org-level prioritization frameworks. Aligns resource allocation to strategic goals."
  },
  {
    skill_id:     "SK-SOFT-007",
    skill_label:  "Mentoring & Knowledge Sharing",
    category:     "soft_skills",
    scope_include: "1:1 mentoring, code reviews as teaching, documentation, tech talks, onboarding, growing others",
    scope_exclude: "Formal people management, performance reviews",
    l1_anchor: "Absorbs knowledge from others. Does not yet share knowledge proactively.",
    l2_anchor: "Answers questions when asked. Writes basic documentation. Gives feedback in code reviews.",
    l3_anchor: "Proactively mentors junior engineers. Runs knowledge-sharing sessions. Creates onboarding resources.",
    l4_anchor: "Builds a culture of learning in the team. Designs mentoring programs. Elevates multiple engineers simultaneously.",
    l5_anchor: "Shapes learning and knowledge culture org-wide. Invests in platforms and programs that scale knowledge transfer."
  },

  # ── Product & Process ─────────────────────────────────────────────────────────
  {
    skill_id:     "SK-PM-001",
    skill_label:  "Product Thinking",
    category:     "product_process",
    scope_include: "User empathy, outcome vs. output thinking, feature trade-offs, success metrics, working with PMs",
    scope_exclude: "Product management as a role, market research, pricing",
    l1_anchor: "Builds what is specified. Has limited view beyond own task.",
    l2_anchor: "Understands the user problem behind a ticket. Asks why before building. Flags UX concerns.",
    l3_anchor: "Actively shapes solutions with product. Proposes simpler alternatives. Defines success metrics for own features.",
    l4_anchor: "Drives product direction for a domain. Leads discovery with PMs. Connects technical decisions to user and business outcomes.",
    l5_anchor: "Shapes org-level product strategy as a technical leader. Bridges business goals and engineering capabilities at the highest level."
  },
  {
    skill_id:     "SK-PM-002",
    skill_label:  "Agile & Scrum Practices",
    category:     "product_process",
    scope_include: "Sprints, retrospectives, standups, backlog grooming, estimation, iterative delivery",
    scope_exclude: "Formal Scrum Master role, project management tools",
    l1_anchor: "Attends ceremonies. Completes assigned tickets. Limited understanding of sprint goals.",
    l2_anchor: "Participates actively in ceremonies. Estimates reliably. Updates tickets consistently.",
    l3_anchor: "Improves team process. Leads retrospectives. Helps define sprint goals. Identifies and removes blockers early.",
    l4_anchor: "Shapes team's agile practice. Drives continuous improvement. Coaches others on effective iteration.",
    l5_anchor: "Defines delivery culture at org level. Drives cross-team agile adoption and process evolution."
  },
  {
    skill_id:     "SK-PM-003",
    skill_label:  "Data-Driven Decision Making",
    category:     "product_process",
    scope_include: "Using metrics to guide decisions, A/B testing, instrumentation, interpreting dashboards, avoiding vanity metrics",
    scope_exclude: "Data engineering, ML modeling, statistical analysis at research depth",
    l1_anchor: "Makes decisions based on intuition or what was asked. Does not instrument features.",
    l2_anchor: "Instruments own features. Reviews dashboards. Uses data to validate assumptions when prompted.",
    l3_anchor: "Drives instrumentation strategy for a feature area. Designs experiments. Challenges decisions not backed by data.",
    l4_anchor: "Defines metrics strategy for the team. Drives data-informed culture. Reviews analytics for correctness and relevance.",
    l5_anchor: "Shapes org-level data culture. Defines the company's north star metrics. Drives investment in analytics infrastructure."
  },
  {
    skill_id:     "SK-PM-004",
    skill_label:  "Stakeholder Management",
    category:     "product_process",
    scope_include: "Managing expectations, navigating competing priorities, influencing without authority, executive communication",
    scope_exclude: "Client sales, account management",
    l1_anchor: "Works within team scope. Minimal external stakeholder interaction.",
    l2_anchor: "Communicates status to direct stakeholders. Manages expectations reactively. Escalates when needed.",
    l3_anchor: "Proactively aligns stakeholders on scope, timelines, and trade-offs. Navigates competing priorities diplomatically.",
    l4_anchor: "Manages complex stakeholder landscapes across teams. Builds trust with senior leaders. Drives alignment on hard decisions.",
    l5_anchor: "Manages exec and board-level stakeholders. Shapes org narrative. Navigates org politics to drive strategic outcomes."
  },
  {
    skill_id:     "SK-PM-005",
    skill_label:  "Technical Writing & Documentation",
    category:     "product_process",
    scope_include: "READMEs, ADRs, runbooks, API docs, design docs, onboarding guides",
    scope_exclude: "Marketing content, user-facing copy, formal technical publications",
    l1_anchor: "Writes documentation only when required. Quality is minimal and often needs revision.",
    l2_anchor: "Documents own work consistently. Writes clear READMEs and code comments. Updates docs when code changes.",
    l3_anchor: "Writes design docs and ADRs proactively. Creates runbooks and onboarding guides. Improves existing docs.",
    l4_anchor: "Defines documentation standards for the team. Reviews docs for clarity and completeness. Drives documentation culture.",
    l5_anchor: "Shapes org-wide documentation strategy. Defines what gets documented, how, and where. Invests in tooling and standards."
  }
].freeze

puts ""
puts "== Seeding B7 Skill Taxonomy (22 pilot skills) =="

B7_SKILLS.each do |attrs|
  skill = SkillTaxonomy.find_or_initialize_by(skill_id: attrs[:skill_id])
  skill.assign_attributes(attrs)

  if skill.save
    action = skill.previously_new_record? ? "Created" : "Updated"
    puts "  #{action}: #{skill.skill_id} — #{skill.skill_label}"
  else
    puts "  ERROR #{attrs[:skill_id]}: #{skill.errors.full_messages.join(', ')}"
  end
end

puts "  Done — #{B7_SKILLS.size} skills seeded."
puts ""

# ── Assessments ─────────────────────────────────────────────────────────────
# We need to set the tenant context for TenantScoped models to work.

puts "== Seeding Assessments =="

ASSESSMENT_TENANT_ID = 1
ASSESSMENT_USER_ID = 1

def find_skill_attrs(skill_id)
  B7_SKILLS.find { |s| s[:skill_id] == skill_id }
end

ASSESSMENTS_DATA = [
  {
    name: "Fullstack Developer Assessment",
    time_limit_min: 60,
    language: "en",
    system_prompt: "You are a senior technical interviewer conducting a comprehensive fullstack developer assessment. Evaluate the candidate across frontend, backend, system design, and soft skills. Ask behavioral and technical questions. Be professional and thorough.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 3, display_order: 1 },
      { skill_id: "SK-ENG-002", expected_level: 3, display_order: 2 },
      { skill_id: "SK-ENG-003", expected_level: 2, display_order: 3 },
      { skill_id: "SK-ENG-004", expected_level: 3, display_order: 4 },
      { skill_id: "SK-ENG-005", expected_level: 3, display_order: 5 },
      { skill_id: "SK-ENG-006", expected_level: 2, display_order: 6 },
      { skill_id: "SK-SOFT-001", expected_level: 3, display_order: 7 },
      { skill_id: "SK-SOFT-002", expected_level: 3, display_order: 8 },
      { skill_id: "SK-PM-001", expected_level: 2, display_order: 9 }
    ]
  },
  {
    name: "Senior Frontend Engineer Assessment",
    time_limit_min: 45,
    language: "en",
    system_prompt: "You are a senior frontend engineer interviewer. Focus on React expertise, state management, performance optimization, and frontend architecture decisions. Evaluate the candidate's depth in frontend technologies and their ability to make architectural trade-offs.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 4, display_order: 1 },
      { skill_id: "SK-ENG-009", expected_level: 4, display_order: 2 },
      { skill_id: "SK-ENG-003", expected_level: 3, display_order: 3 },
      { skill_id: "SK-ENG-006", expected_level: 3, display_order: 4 },
      { skill_id: "SK-SOFT-001", expected_level: 3, display_order: 5 },
      { skill_id: "SK-PM-001", expected_level: 3, display_order: 6 }
    ]
  },
  {
    name: "Backend Developer Assessment (Node.js)",
    time_limit_min: 45,
    language: "en",
    system_prompt: "You are a backend engineering interviewer specializing in Node.js and API design. Evaluate the candidate's understanding of backend patterns, database design, API architecture, and system reliability.",
    skills: [
      { skill_id: "SK-ENG-002", expected_level: 3, display_order: 1 },
      { skill_id: "SK-ENG-004", expected_level: 3, display_order: 2 },
      { skill_id: "SK-ENG-005", expected_level: 3, display_order: 3 },
      { skill_id: "SK-ENG-003", expected_level: 3, display_order: 4 },
      { skill_id: "SK-ENG-006", expected_level: 2, display_order: 5 },
      { skill_id: "SK-SOFT-002", expected_level: 3, display_order: 6 }
    ]
  },
  {
    name: "DevOps Engineer Assessment",
    time_limit_min: 60,
    language: "en",
    system_prompt: "You are a DevOps and infrastructure interviewer. Evaluate CI/CD knowledge, cloud infrastructure, Docker, monitoring, and incident response. Focus on practical experience and production reliability.",
    skills: [
      { skill_id: "SK-ENG-007", expected_level: 4, display_order: 1 },
      { skill_id: "SK-ENG-008", expected_level: 4, display_order: 2 },
      { skill_id: "SK-ENG-006", expected_level: 3, display_order: 3 },
      { skill_id: "SK-ENG-010", expected_level: 3, display_order: 4 },
      { skill_id: "SK-ENG-003", expected_level: 3, display_order: 5 },
      { skill_id: "SK-SOFT-001", expected_level: 3, display_order: 6 }
    ]
  },
  {
    name: "Tech Lead Assessment",
    time_limit_min: 90,
    language: "en",
    system_prompt: "You are interviewing for a Tech Lead position. Evaluate leadership, system design, mentoring ability, product thinking, and technical depth across the stack. Focus on decision-making, trade-offs, and stakeholder management.",
    skills: [
      { skill_id: "SK-ENG-003", expected_level: 4, display_order: 1 },
      { skill_id: "SK-SOFT-004", expected_level: 4, display_order: 2 },
      { skill_id: "SK-SOFT-007", expected_level: 4, display_order: 3 },
      { skill_id: "SK-PM-001", expected_level: 4, display_order: 4 },
      { skill_id: "SK-PM-004", expected_level: 3, display_order: 5 },
      { skill_id: "SK-SOFT-001", expected_level: 4, display_order: 6 },
      { skill_id: "SK-PM-002", expected_level: 3, display_order: 7 },
      { skill_id: "SK-PM-003", expected_level: 3, display_order: 8 }
    ]
  },
  {
    name: "Junior Developer Assessment (Bahasa Indonesia)",
    time_limit_min: 30,
    language: "id",
    system_prompt: "Anda adalah interviewer teknologi yang melakukan asesmen untuk posisi Junior Developer. Evaluasi pemahaman kandidat tentang dasar-dasar programming, kemampuan belajar, dan soft skills. Gunakan Bahasa Indonesia dalam wawancara.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 2, display_order: 1 },
      { skill_id: "SK-ENG-002", expected_level: 2, display_order: 2 },
      { skill_id: "SK-SOFT-002", expected_level: 2, display_order: 3 },
      { skill_id: "SK-SOFT-005", expected_level: 3, display_order: 4 },
      { skill_id: "SK-SOFT-001", expected_level: 2, display_order: 5 }
    ]
  },
  {
    name: "Product Manager Technical Assessment",
    time_limit_min: 45,
    language: "en",
    system_prompt: "You are interviewing a Product Manager candidate. Evaluate their technical understanding, product thinking, data-driven decision making, and stakeholder management. Focus on how they bridge business and engineering.",
    skills: [
      { skill_id: "SK-PM-001", expected_level: 4, display_order: 1 },
      { skill_id: "SK-PM-003", expected_level: 4, display_order: 2 },
      { skill_id: "SK-PM-004", expected_level: 4, display_order: 3 },
      { skill_id: "SK-PM-002", expected_level: 3, display_order: 4 },
      { skill_id: "SK-SOFT-001", expected_level: 4, display_order: 5 },
      { skill_id: "SK-SOFT-003", expected_level: 3, display_order: 6 }
    ]
  },
  {
    name: "Quick Screening - Software Engineer",
    time_limit_min: 10,
    language: "en",
    system_prompt: "This is a quick 10-minute screening interview. Ask 2-3 high-level questions to assess basic technical competence and communication skills. Keep it efficient.",
    skills: [
      { skill_id: "SK-ENG-003", expected_level: 2, display_order: 1 },
      { skill_id: "SK-SOFT-001", expected_level: 2, display_order: 2 },
      { skill_id: "SK-SOFT-002", expected_level: 2, display_order: 3 }
    ]
  }
]

assessment_count = 0
ASSESSMENTS_DATA.each do |data|
  assessment = Assessment.find_or_initialize_by(
    name: data[:name],
    tenant_id: ASSESSMENT_TENANT_ID
  )

  assessment.assign_attributes(
    created_by: ASSESSMENT_USER_ID,
    time_limit_min: data[:time_limit_min],
    language: data[:language],
    system_prompt: data[:system_prompt]
  )

  if assessment.save
    action = assessment.previously_new_record? ? "Created" : "Updated"
    puts "  #{action}: #{assessment.name} (#{assessment.time_limit_min}min, #{assessment.language})"

    data[:skills].each do |skill_data|
      skill_attrs = find_skill_attrs(skill_data[:skill_id])
      next unless skill_attrs

      skill = AssessmentSkill.find_or_initialize_by(
        assessment: assessment,
        skill_id: skill_data[:skill_id]
      )

      skill.assign_attributes(
        skill_label: skill_attrs[:skill_label],
        is_custom: false,
        scope_include: skill_attrs[:scope_include],
        scope_exclude: skill_attrs[:scope_exclude],
        l1_anchor: skill_attrs[:l1_anchor],
        l2_anchor: skill_attrs[:l2_anchor],
        l3_anchor: skill_attrs[:l3_anchor],
        l4_anchor: skill_attrs[:l4_anchor],
        l5_anchor: skill_attrs[:l5_anchor],
        expected_level: skill_data[:expected_level],
        display_order: skill_data[:display_order]
      )

      if skill.save
        assessment_count += 1
      else
        puts "    ERROR skill #{skill_data[:skill_id]}: #{skill.errors.full_messages.join(', ')}"
      end
    end
  else
    puts "  ERROR: #{assessment.errors.full_messages.join(', ')}"
  end
end

puts "  Done — #{ASSESSMENTS_DATA.size} assessments, #{assessment_count} skills seeded."
puts ""

# ── Vacancies ───────────────────────────────────────────────────────────────

puts "== Seeding Vacancies =="

VACANCIES_DATA = [
  {
    role_title: "Senior Fullstack Engineer",
    culture_dimensions: "Strong ownership mentality, collaborative, comfortable with ambiguity, values code quality and clean architecture.",
    competency_expectations: "3+ years fullstack experience. Strong in React and Node.js. Understands system design and database optimization. Comfortable with CI/CD and cloud deployment.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 4 },
      { skill_id: "SK-ENG-002", expected_level: 4 },
      { skill_id: "SK-ENG-003", expected_level: 3 },
      { skill_id: "SK-ENG-004", expected_level: 3 },
      { skill_id: "SK-ENG-005", expected_level: 3 },
      { skill_id: "SK-SOFT-001", expected_level: 3 },
      { skill_id: "SK-SOFT-004", expected_level: 3 }
    ]
  },
  {
    role_title: "Frontend Engineer - React Specialist",
    culture_dimensions: "Detail-oriented, design-conscious, passionate about user experience and performance. Proactive in suggesting UI improvements.",
    competency_expectations: "2+ years React experience. Deep understanding of hooks, state management, and component architecture. Experience with TypeScript and testing.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 4 },
      { skill_id: "SK-ENG-009", expected_level: 3 },
      { skill_id: "SK-ENG-006", expected_level: 3 },
      { skill_id: "SK-SOFT-001", expected_level: 3 },
      { skill_id: "SK-PM-001", expected_level: 2 }
    ]
  },
  {
    role_title: "Backend Engineer - API & Data",
    culture_dimensions: "Data-driven, methodical, values reliability and observability. Comfortable with complex data flows and async processing.",
    competency_expectations: "2+ years backend experience. Strong in API design, database optimization, and background job processing. Experience with PostgreSQL preferred.",
    skills: [
      { skill_id: "SK-ENG-002", expected_level: 4 },
      { skill_id: "SK-ENG-004", expected_level: 4 },
      { skill_id: "SK-ENG-005", expected_level: 3 },
      { skill_id: "SK-ENG-006", expected_level: 3 },
      { skill_id: "SK-SOFT-002", expected_level: 3 }
    ]
  },
  {
    role_title: "DevOps / Platform Engineer",
    culture_dimensions: "Proactive about reliability, thinks in systems, values automation and monitoring. Comfortable with on-call and incident response.",
    competency_expectations: "3+ years DevOps experience. Strong in Docker, CI/CD, cloud infrastructure (AWS/GCP). Experience with monitoring and alerting systems.",
    skills: [
      { skill_id: "SK-ENG-007", expected_level: 4 },
      { skill_id: "SK-ENG-008", expected_level: 4 },
      { skill_id: "SK-ENG-010", expected_level: 3 },
      { skill_id: "SK-ENG-003", expected_level: 3 },
      { skill_id: "SK-SOFT-001", expected_level: 3 }
    ]
  },
  {
    role_title: "Tech Lead - Engineering",
    culture_dimensions: "Natural leader, mentors others, balances technical depth with strategic thinking. Strong communicator across technical and non-technical stakeholders.",
    competency_expectations: "5+ years engineering experience, 2+ years leading teams. Strong system design, mentoring, and product thinking. Track record of shipping complex features.",
    skills: [
      { skill_id: "SK-ENG-003", expected_level: 5 },
      { skill_id: "SK-SOFT-004", expected_level: 4 },
      { skill_id: "SK-SOFT-007", expected_level: 4 },
      { skill_id: "SK-PM-001", expected_level: 4 },
      { skill_id: "SK-PM-004", expected_level: 4 },
      { skill_id: "SK-SOFT-001", expected_level: 4 }
    ]
  },
  {
    role_title: "Junior Software Developer",
    culture_dimensions: "Eager to learn, growth mindset, humble, collaborative. Comfortable asking questions and receiving feedback.",
    competency_expectations: "0-1 year experience or fresh graduate. Basic programming knowledge in any language. Shows potential and willingness to learn.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 2 },
      { skill_id: "SK-ENG-002", expected_level: 2 },
      { skill_id: "SK-SOFT-005", expected_level: 3 },
      { skill_id: "SK-SOFT-002", expected_level: 2 },
      { skill_id: "SK-SOFT-001", expected_level: 2 }
    ]
  },
  {
    role_title: "Mobile Developer (React Native)",
    culture_dimensions: "User-focused, performance-conscious, cross-platform thinker. Values code sharing and native experience parity.",
    competency_expectations: "2+ years React Native experience. Understanding of native iOS/Android concepts. Experience with state management and offline-first patterns.",
    skills: [
      { skill_id: "SK-ENG-001", expected_level: 3 },
      { skill_id: "SK-ENG-009", expected_level: 3 },
      { skill_id: "SK-ENG-006", expected_level: 2 },
      { skill_id: "SK-SOFT-001", expected_level: 3 },
      { skill_id: "SK-PM-001", expected_level: 2 }
    ]
  },
  {
    role_title: "QA / Test Engineer",
    culture_dimensions: "Quality advocate, detail-oriented, thinks from user perspective. Comfortable with automation and manual testing.",
    competency_expectations: "2+ years QA experience. Strong in test strategy, automation (Jest, Cypress, Playwright), and CI/CD integration. Understands API testing.",
    skills: [
      { skill_id: "SK-ENG-006", expected_level: 4 },
      { skill_id: "SK-ENG-005", expected_level: 2 },
      { skill_id: "SK-SOFT-002", expected_level: 3 },
      { skill_id: "SK-SOFT-001", expected_level: 3 },
      { skill_id: "SK-PM-003", expected_level: 2 }
    ]
  }
]

vacancy_count = 0
VACANCIES_DATA.each do |data|
  vacancy = Vacancy.find_or_initialize_by(
    role_title: data[:role_title],
    tenant_id: ASSESSMENT_TENANT_ID
  )

  vacancy.assign_attributes(
    created_by: ASSESSMENT_USER_ID,
    culture_dimensions: data[:culture_dimensions],
    competency_expectations: data[:competency_expectations]
  )

  if vacancy.save
    action = vacancy.previously_new_record? ? "Created" : "Updated"
    puts "  #{action}: #{vacancy.role_title}"

    data[:skills].each do |skill_data|
      skill_attrs = find_skill_attrs(skill_data[:skill_id])
      next unless skill_attrs

      skill = VacancySkill.find_or_initialize_by(
        vacancy: vacancy,
        skill_id: skill_data[:skill_id]
      )

      skill.assign_attributes(
        skill_label: skill_attrs[:skill_label],
        expected_level: skill_data[:expected_level]
      )

      if skill.save
        vacancy_count += 1
      else
        puts "    ERROR skill #{skill_data[:skill_id]}: #{skill.errors.full_messages.join(', ')}"
      end
    end
  else
    puts "  ERROR: #{vacancy.errors.full_messages.join(', ')}"
  end
end

puts "  Done — #{VACANCIES_DATA.size} vacancies, #{vacancy_count} skills seeded."
puts ""

# ── Sessions (with transcripts, coverage, portfolios) ───────────────────────

puts "== Seeding Sessions & Portfolios =="

# Helper to generate realistic transcript data
def generate_transcript_turns(session_id, assessment_skills)
  turns = []
  turn_number = 1

  # Opening
  turns << { session_id: session_id, turn_number: turn_number, speaker: 'ai',
             text: "Welcome to your interview session. I'm here to assess your skills across several areas. Let's begin with some questions about your experience. Can you tell me about your background and what technologies you've worked with?" }
  turn_number += 1

  # Generate 8-15 turns
  num_turns = rand(8..15)
  candidate_responses = [
    "I have experience working with React and Node.js in my previous projects. I've built several fullstack applications using TypeScript and PostgreSQL.",
    "In my last role, I was responsible for designing the API architecture and implementing the database schema. I used PostgreSQL with proper indexing for performance.",
    "I believe in writing clean, maintainable code. I follow SOLID principles and write unit tests for critical paths. I also do code reviews for my team.",
    "When faced with a complex problem, I break it down into smaller pieces and tackle each one. I also consider the trade-offs between different approaches.",
    "I've worked in agile teams with two-week sprints. I'm comfortable with daily standups, sprint planning, and retrospectives.",
    "I think communication is key in a team. I try to explain technical concepts clearly and listen actively to others' ideas.",
    "For state management in React, I typically use Redux Toolkit or Context API depending on the complexity. I prefer Redux for larger apps.",
    "I've set up CI/CD pipelines using GitHub Actions. I automated testing, linting, and deployment to staging environments.",
    "I understand the importance of security. I always validate inputs, use parameterized queries, and never commit secrets to version control.",
    "I've mentored junior developers by pairing with them, reviewing their code, and helping them understand architectural decisions.",
    "One project I'm proud of is a real-time collaboration tool I built using WebSockets. It handled 500+ concurrent users.",
    "I think product thinking is important for engineers. I try to understand the user problem before jumping into implementation.",
    "I'm always learning new technologies. Recently I've been exploring Rust and WebAssembly for performance-critical features.",
    "I've handled production incidents by following runbooks, communicating status to stakeholders, and doing thorough post-mortems."
  ]

  num_turns.times do
    # AI question
    skill = assessment_skills.sample
    ai_question = case skill[:skill_label]
    when /React|Frontend/
      "Can you describe your experience with React component architecture? How do you handle state management in complex applications?"
    when /Backend|Node/
      "Tell me about your experience designing REST APIs. How do you handle error cases and ensure API reliability?"
    when /System Design|Architecture/
      "How would you design a real-time chat system that needs to scale to thousands of concurrent users?"
    when /Database|SQL/
      "Describe your approach to database schema design. How do you optimize slow queries?"
    when /Testing/
      "What's your testing strategy? How do you decide what to test and how thoroughly?"
    when /DevOps|CI/
      "Walk me through your experience with CI/CD pipelines. How do you ensure deployments are reliable?"
    when /Security/
      "What security considerations do you keep in mind when building web applications?"
    when /Communication|Soft/
      "Tell me about a time you had to explain a complex technical concept to a non-technical stakeholder."
    when /Leadership|Ownership/
      "Describe a situation where you took initiative on a project without being asked. What was the outcome?"
    when /Product/
      "How do you balance technical perfection with shipping features quickly?"
    else
      "Can you tell me more about your experience with #{skill[:skill_label]}?"
    end

    turns << { session_id: session_id, turn_number: turn_number, speaker: 'ai', text: ai_question }
    turn_number += 1

    # Candidate response
    turns << { session_id: session_id, turn_number: turn_number, speaker: 'candidate',
               text: candidate_responses.sample }
    turn_number += 1
  end

  # Closing
  turns << { session_id: session_id, turn_number: turn_number, speaker: 'ai',
             text: "Thank you for your time today. That concludes our interview. We'll review your responses and get back to you soon." }

  turns
end

session_data = [
  # Ended sessions with portfolios
  { assessment_name: "Fullstack Developer Assessment", status: "ended", end_reason: "all_covered",
    candidate_id: 101, candidate_name: "Budi Santoso",
    started_at: 3.hours.ago, ended_at: 1.hour.ago, duration_seconds: 2400,
    portfolio_status: "complete", portfolio_generated: true },
  { assessment_name: "Fullstack Developer Assessment", status: "ended", end_reason: "time_ceiling",
    candidate_id: 102, candidate_name: "Siti Rahayu",
    started_at: 5.hours.ago, ended_at: 3.hours.ago, duration_seconds: 2700,
    portfolio_status: "complete", portfolio_generated: true },
  { assessment_name: "Senior Frontend Engineer Assessment", status: "ended", end_reason: "all_covered",
    candidate_id: 103, candidate_name: "Andi Wijaya",
    started_at: 1.day.ago, ended_at: 1.day.ago + 40.minutes, duration_seconds: 2400,
    portfolio_status: "complete", portfolio_generated: true },
  { assessment_name: "Backend Developer Assessment (Node.js)", status: "ended", end_reason: "manual_assessor",
    candidate_id: 104, candidate_name: "Dewi Lestari",
    started_at: 2.days.ago, ended_at: 2.days.ago + 35.minutes, duration_seconds: 2100,
    portfolio_status: "complete", portfolio_generated: true },
  { assessment_name: "DevOps Engineer Assessment", status: "ended", end_reason: "all_covered",
    candidate_id: 105, candidate_name: "Rizky Pratama",
    started_at: 2.days.ago, ended_at: 2.days.ago + 55.minutes, duration_seconds: 3300,
    portfolio_status: "complete", portfolio_generated: true },
  { assessment_name: "Junior Developer Assessment (Bahasa Indonesia)", status: "ended", end_reason: "all_covered",
    candidate_id: 106, candidate_name: "Maya Putri",
    started_at: 3.days.ago, ended_at: 3.days.ago + 25.minutes, duration_seconds: 1500,
    portfolio_status: "complete", portfolio_generated: true },
  # Active sessions
  { assessment_name: "Fullstack Developer Assessment", status: "active",
    candidate_id: 107, candidate_name: "Fajar Nugroho",
    started_at: 30.minutes.ago, portfolio_status: "pending" },
  { assessment_name: "Tech Lead Assessment", status: "active",
    candidate_id: 108, candidate_name: "Rina Susanti",
    started_at: 15.minutes.ago, portfolio_status: "pending" },
  # Pending sessions
  { assessment_name: "Senior Frontend Engineer Assessment", status: "pending",
    candidate_id: 109, candidate_name: "Hendra Kurniawan" },
  { assessment_name: "Quick Screening - Software Engineer", status: "pending",
    candidate_id: 110, candidate_name: "Lestari Indah" },
  # Failed session
  { assessment_name: "Backend Developer Assessment (Node.js)", status: "failed", end_reason: "error",
    candidate_id: 111, candidate_name: "Tommy Sugiarto",
    started_at: 1.day.ago, ended_at: 1.day.ago + 5.minutes, duration_seconds: 300,
    portfolio_status: "failed" }
]

session_count = 0
session_data.each_with_index do |data, idx|
  assessment = Assessment.find_by(name: data[:assessment_name], tenant_id: ASSESSMENT_TENANT_ID)
  next unless assessment

  session = Session.find_or_initialize_by(
    invite_token: SecureRandom.hex(20),
    tenant_id: ASSESSMENT_TENANT_ID
  )

  # Use predictable invite token for existing sessions
  existing_session = Session.find_by(
    candidate_id: data[:candidate_id],
    tenant_id: ASSESSMENT_TENANT_ID
  )

  if existing_session
    session = existing_session
    puts "  Session for #{data[:candidate_name]} already exists (skipped)"
    next
  end

  session.assign_attributes(
    assessment: assessment,
    candidate_id: data[:candidate_id],
    candidate_name: data[:candidate_name],
    status: data[:status],
    end_reason: data[:end_reason],
    started_at: data[:started_at],
    ended_at: data[:ended_at],
    duration_seconds: data[:duration_seconds]
  )

  if session.save
    session_count += 1
    puts "  Session: #{data[:candidate_name]} — #{data[:status]} (#{assessment.name})"

    # Create coverage maps for ended/active sessions
    if %w[ended active].include?(data[:status])
      assessment.assessment_skills.each do |a_skill|
        states = if data[:status] == 'ended'
                   ['covered', 'covered', 'covered', 'partial']
                 else
                   ['not_yet', 'initiated', 'partial']
                 end

        CoverageMap.create!(
          session: session,
          skill_id: a_skill.skill_id,
          skill_label: a_skill.skill_label,
          is_discovered: false,
          state: states.sample,
          probe_count: data[:status] == 'ended' ? rand(2..6) : rand(0..2),
          last_signal: "Probe completed for #{a_skill.skill_label}"
        )
      end
    end

    # Create transcript turns for ended/active sessions
    if %w[ended active].include?(data[:status])
      turns = generate_transcript_turns(session.id, assessment.assessment_skills)
      turns.each do |turn_attrs|
        TranscriptTurn.create!(turn_attrs)
      end
    end

    # Create portfolio for ended sessions
    if data[:portfolio_generated] && data[:status] == 'ended'
      portfolio = Portfolio.create!(
        session: session,
        candidate_id: data[:candidate_id],
        generation_status: data[:portfolio_status],
        generated_at: data[:portfolio_status] == 'complete' ? data[:ended_at] : nil,
        generation_error: data[:portfolio_status] == 'failed' ? "Gemini API timeout after 30s" : nil
      )

      # Create portfolio skills
      assessment.assessment_skills.each do |a_skill|
        ai_level = case data[:portfolio_status]
                   when 'complete'
                     levels = [a_skill.expected_level - 1, a_skill.expected_level, a_skill.expected_level + 1].select { |l| l >= 1 && l <= 5 }
                     levels.sample
                   when 'failed'
                     nil
                   end
        next unless ai_level

        confidence = ['high', 'medium', 'medium', 'low'].sample
        PortfolioSkill.create!(
          portfolio: portfolio,
          skill_id: a_skill.skill_id,
          skill_label: a_skill.skill_label,
          is_discovered: false,
          ai_level: ai_level,
          ai_confidence: confidence,
          evidence: [
            "Candidate demonstrated understanding of #{a_skill.skill_label.downcase} concepts",
            "Applied practical knowledge during the interview"
          ],
          competency_summary: "Shows #{confidence} competence in #{a_skill.skill_label}. Level #{ai_level} based on interview responses."
        )
      end

      puts "    Portfolio: #{data[:portfolio_status]} (#{assessment.assessment_skills.size} skills)"
    end
  else
    puts "  ERROR session: #{session.errors.full_messages.join(', ')}"
  end
end

puts "  Done — #{session_count} sessions seeded."
puts ""

# ── Fit-Gap Reports ─────────────────────────────────────────────────────────

puts "== Seeding Fit-Gap Reports =="

fit_gap_count = 0
Portfolio.complete.includes(:session, :portfolio_skills).each do |portfolio|
  session = portfolio.session
  next unless session

  # Find matching vacancy (random match)
  vacancy = Vacancy.where(tenant_id: ASSESSMENT_TENANT_ID).order('RANDOM()').first
  next unless vacancy

  # Skip if report already exists
  next if FitGapReport.exists?(portfolio: portfolio, vacancy: vacancy)

  skill_comparisons = []
  vacancy.vacancy_skills.each do |v_skill|
    p_skill = portfolio.portfolio_skills.find_by(skill_id: v_skill.skill_id)

    if p_skill
      result = if p_skill.ai_level >= v_skill.expected_level
                 p_skill.ai_level > v_skill.expected_level ? 'exceed' : 'match'
               else
                 'gap'
               end

      skill_comparisons << {
        skill_id: v_skill.skill_id,
        skill_label: v_skill.skill_label,
        expected_level: v_skill.expected_level,
        actual_level: p_skill.ai_level,
        confidence: p_skill.ai_confidence,
        result: result
      }
    else
      skill_comparisons << {
        skill_id: v_skill.skill_id,
        skill_label: v_skill.skill_label,
        expected_level: v_skill.expected_level,
        actual_level: nil,
        confidence: nil,
        result: 'not_assessed'
      }
    end
  end

  match_count = skill_comparisons.count { |sc| sc[:result] == 'match' }
  gap_count = skill_comparisons.count { |sc| sc[:result] == 'gap' }
  exceed_count = skill_comparisons.count { |sc| sc[:result] == 'exceed' }

  FitGapReport.create!(
    portfolio: portfolio,
    vacancy: vacancy,
    skill_comparisons: skill_comparisons,
    culture_narrative: "Candidate demonstrates #{['strong', 'moderate', 'developing'].sample} cultural alignment with the team's values around #{['ownership', 'collaboration', 'communication'].sample}.",
    overall_narrative: "Overall assessment: #{match_count} matches, #{gap_count} gaps, #{exceed_count} exceeds out of #{skill_comparisons.size} skills evaluated. #{gap_count > 0 ? 'Some areas need development.' : 'Strong fit across all evaluated skills.'}"
  )

  fit_gap_count += 1
  puts "  Fit-Gap: #{portfolio.candidate_id} → #{vacancy.role_title}"
end

puts "  Done — #{fit_gap_count} fit-gap reports seeded."
puts ""

# ── Assessor Overrides (sample) ─────────────────────────────────────────────

puts "== Seeding Assessor Overrides =="

override_count = 0
PortfolioSkill.includes(:portfolio).where(portfolios: { generation_status: 'complete' }).limit(10).each do |p_skill|
  next if p_skill.assessor_override

  # Randomly decide whether to add override (50% chance)
  next unless rand(2) == 1

  override_level = [p_skill.ai_level - 1, p_skill.ai_level, p_skill.ai_level + 1]
                    .select { |l| l >= 1 && l <= 5 }
                    .sample

  AssessorOverride.create!(
    portfolio_skill: p_skill,
    ai_level: p_skill.ai_level,
    override_level: override_level,
    assessor_notes: "After reviewing the interview transcript, I believe the candidate's actual level is #{override_level}. #{override_level > p_skill.ai_level ? 'Showed stronger evidence than AI detected.' : 'Some responses indicated less depth than AI assessed.'}",
    overridden_by: ASSESSMENT_USER_ID,
    overridden_at: Time.current
  )

  override_count += 1
  puts "  Override: #{p_skill.skill_label} (AI: #{p_skill.ai_level} → Assessor: #{override_level})"
end

puts "  Done — #{override_count} assessor overrides seeded."
puts ""

# ── Print usage instructions ──────────────────────────────────────────────────

org = ActiveRecord::Base.connection.select_one(
  "SELECT id, scheme FROM public.organizations WHERE scheme = '#{TEST_ORG[:scheme]}' LIMIT 1"
)

total_assessments = Assessment.where(tenant_id: ASSESSMENT_TENANT_ID).count
total_vacancies = Vacancy.where(tenant_id: ASSESSMENT_TENANT_ID).count
total_sessions = Session.where(tenant_id: ASSESSMENT_TENANT_ID).count
total_portfolios = Portfolio.count
total_fit_gaps = FitGapReport.count

puts ""
puts "== Summary =="
puts "  Assessments    : #{total_assessments}"
puts "  Vacancies      : #{total_vacancies}"
puts "  Sessions       : #{total_sessions}"
puts "  Portfolios     : #{total_portfolios}"
puts "  Fit-Gap Reports: #{total_fit_gaps}"
puts ""
puts "== Done! =="
puts ""
puts "Your test organization:"
puts "  id     : #{org['id']}"
puts "  scheme : #{org['scheme']}"
puts ""
puts "To mint a JWT for testing, open the Rails console:"
puts ""
puts "  bundle exec rails console"
puts ""
puts "Then run:"
puts ""
puts "  # Assessor / admin token (can create assessments, view sessions, etc.)"
puts "  token = JsonWebToken.encode({ user_id: 1, role: 'admin', scheme: '#{TEST_ORG[:scheme]}' })"
puts "  puts token"
puts ""
puts "  # Candidate token (used in WebSocket ?token= param)"
puts "  token = JsonWebToken.encode({ user_id: 2, role: 'student', scheme: '#{TEST_ORG[:scheme]}' })"
puts "  puts token"
puts ""
puts "Then hit the API:"
puts ""
puts "  curl -s http://localhost:3001/api/v1/health"
puts ""
puts "  curl -s -H 'Authorization: Bearer <your_token>' \\"
puts "       http://localhost:3001/api/v1/assessments"
puts ""
