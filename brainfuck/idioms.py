"""The five long pieces of brainfuck that the compiler writes and that the translator knows by heart.

Each one is ordinary brainfuck and does its work in any interpreter. The translator only does the same
work in fewer steps. `test.py` runs both and compares them.
"""

# Cells: a b r 0          ->  0 0 r+a*b 0
MULTIPLY = "[->[->+>+<<]>>[-<<+>>]<<<]>[-]<"
# Cells: n d 0 0 0 0      ->  0 d-n%d n%d n/d 0 0        (d is 2 or more)
DIVIDE = "[->-[>+>>]>[+[-<+>]>+>>]<<<<<]"
# Cells: a b 0 0          ->  0 max(b-a,0) 0 0
COMPARE = "[->[->+>+<<]>>[-<<+>>]<[[-]<->]<<]"

# The memory has four cells for each number: a counter, the way back, a parcel and the number itself.
# The counter walks to the right and becomes the way back.
LOAD = (  # Cells: i 0 0 . in slot 0  ->  0 0 slot[i] .
    "[[->>>>+<<<<]>[->>>>+<<<<]>>>->+<]"
    ">>>[-<+<<+>>>]<<<[->>>+<<<]"
    ">[[-<<<<+>>>>]>[-<<<<+>>>>]<<<<<-]<"
)
STORE = (  # Cells: i 0 v . in slot 0  ->  0 0 0 ., and slot[i] is v
    "[[->>>>+<<<<]>[->>>>+<<<<]>[->>>>+<<<<]>>->+<]"
    ">>>[-]<[->+<]<<"
    ">[[-<<<<+>>>>]<<<<-]<"
)
