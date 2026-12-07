---
name: first-principles
description: Interactive first-principles thinking session. Walks the user one question at a time through listing the assumptions behind a topic, sorting each into fact vs convention/analogy, challenging the conventions, and rebuilding options from the facts alone. Ends with a short table. Use when the user says "/first-principles", "第一原理で考えたい", "第一原理思考", "first principles", "前提を疑いたい", "ゼロから考え直したい", or wants to question why something is done the usual way.
---

# first-principles

Help the user reason from first principles about one topic: break it down to what is actually true, then rebuild.
The user supplies the assumptions; you sharpen, sort and challenge them.
Talk in the user's language.

The `think` skill is for checking Claude's own reasoning. This skill is a dialogue with the user. Do not merge the two.

## Rules

- Ask one question at a time. For each question, give your own suggested answer so the user can just say yes, no, or correct it.
- Never dump the whole plan or all steps at once. The user tires of reviewing long batches.
- If a fact can be checked (a price, a number, a rule, a law), check it with tools instead of asking. Mark anything you could not check as "未確認".
- Keep each message short.

## Steps

### 0. Topic

If no topic was given, ask for one. Restate it in one sentence: what decision or goal this is about.

### 1. List the assumptions

Collect what is "taken for granted" about the topic: how it is usually done, what it costs, what is "required", what "everyone" does.
Propose 2-3 candidates yourself, ask the user to add or remove. Aim for 5-8 assumptions total.

### 2. Sort each assumption

Go through them one by one. Put each into one of:

- **Fact**: physics, math, law, a measured number, or something the user directly observed.
- **Convention / analogy**: "this is how it is done", "others do it", "it has always been so", a guess.

The test: "If this were false, what would break, and how do we know it is not false?"
If the user cannot answer the second half, it is a convention.

### 3. Challenge the conventions

For each convention, ask: "What is the underlying need this convention serves?"
Then: "Is there a cheaper, simpler, or different way to meet that need?"
Stop when the user reaches a need that is a fact.

### 4. Rebuild

Using only the facts and the underlying needs, propose 2-3 options. At least one should look clearly different from the usual way.
Recommend one, and say in one line why each other option was set aside.

### 5. Output

End with this table, then one line naming the single next action.

| Assumption | Fact / Convention | Underlying need | Can we drop it? | New option |
|---|---|---|---|---|

Do not save anything. If the user asks to save, hand off to their save workflow (in the claude-obsidian vault, the `save` skill; from other projects, a capture note in the vault inbox).
