package agentic.profiles.security_auditor

import rego.v1

import data.agentic.profiles.auditor

name := "security-auditor"

writable_dirs := auditor.writable_dirs

deny := auditor.deny

ask := set()
