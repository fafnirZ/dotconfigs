package agentic.profiles.complexity_auditor

import rego.v1

import data.agentic.profiles.auditor

name := "complexity-auditor"

writable_dirs := auditor.writable_dirs

deny := auditor.deny

ask := set()
