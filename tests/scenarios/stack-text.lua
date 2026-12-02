-- How many stacks a number of units fills, as the Sell tab says it.
local ns = Boot()
check("two stacks, the second one part full", ns.StackText(36, 20), "2 stacks")
check("exactly one", ns.StackText(20, 20), "1 stack")
check("exactly two", ns.StackText(40, 20), "2 stacks")
check("under a stack says nothing", ns.StackText(5, 20), nil)
check("nor does an item that does not stack", ns.StackText(3, 1), nil)
check("nor one whose stack size is not known", ns.StackText(36, nil), nil)
