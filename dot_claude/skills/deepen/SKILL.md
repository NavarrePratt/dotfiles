---
name: deepen
description: Reframes a task as a deeper version of itself, not a bigger one. Invoked by the user as /deepen.
argument-hint: "[task, issue, or prompt]"
disable-model-invocation: true
---

Source: https://felixrieseberg.com/how-to-be-more-ambitious-a-tutorial-for-humans-with-models/

Task: $ARGUMENTS
If no task is given, use the task under discussion. If it is unclear which task that is, ask me before continuing. If the task points to an issue, pull request, or file, read it first.

I want a deeper version of this task, not a bigger one. Before rewriting it: (1) say what a top professional in this field would do here that I'm not asking for; (2) name the rawest material they would start from instead of what has already been digested for me; (3) name the specific methods and tools they would use; (4) say what, other than you or me, would show the result is right. Then rewrite my prompt to ask for exactly that.
