# Explain follows shared delimiters through arrows and quoted arguments.
import Base
import ../src/tools/explain.bend as Explain

# LAW: a function arrow leaves the enclosing application open.
law function_arrow_preserves_argument_path:
  for expected: String
  for observed: String
  {Explain.position("Box<@_:U32 -> Bool, Nat" ++ expected, "Box<@_:U32 -> Bool, String" ++ observed) == "2" : String}

# LAW: a lambda arrow leaves the enclosing application open.
law lambda_arrow_preserves_argument_path:
  for expected: String
  for observed: String
  {Explain.position("Box<x => x, Nat" ++ expected, "Box<x => x, String" ++ observed) == "2" : String}

# LAW: adjacent closing angles each close one level after an arrow.
law adjacent_angles_close_nested_arguments:
  for expected: String
  for observed: String
  {Explain.position("Outer<Mid<Inner<@_:U32 -> Bool>>, Nat" ++ expected, "Outer<Mid<Inner<@_:U32 -> Bool>>, String" ++ observed) == "2" : String}

# LAW: delimiters inside strings and characters do not change the path.
law quoted_delimiters_preserve_argument_path:
  for expected: String
  for observed: String
  {Explain.position("Box<\"\\\">,([<]\", '>', Nat" ++ expected, "Box<\"\\\">,([<]\", '>', String" ++ observed) == "3" : String}

# LAW: a difference inside a quoted argument retains that argument's path.
law difference_inside_quoted_argument:
  for expected: String
  for observed: String
  {Explain.position("Box<\"x,a" ++ expected, "Box<\"x,b" ++ observed) == "1" : String}
