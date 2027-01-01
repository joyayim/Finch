import Testing
@testable import FinchKit

@Suite("Agent prompt previews")
struct AgentPromptTemplateTests {
    @Test func previewPreservesUnresolvedVariablesAndDoesNotExpandReplacementText() {
        let template = "{{ 名称 }} — {{target}} — {{ 名称 }} — {{missing}}"
        #expect(AgentPromptTemplate.variables(in: template) == ["名称", "target", "missing"])
        #expect(AgentPromptTemplate.render(template, using: ["名称": "{{target}}", "target": "$1"]) == "{{target}} — $1 — {{target}} — {{missing}}")
    }
}
