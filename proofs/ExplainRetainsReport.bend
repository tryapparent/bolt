# Proofs for ExplainRetainsReport.
import Base
import ../laws/ExplainRetainsReport.bend as Laws

def Laws.explain_retains_report(_raw):
  {==}

def Laws.explain_without_expected(observed):
  match observed:
    case None{}:
      {==}
    case Some{_x}:
      {==}

def Laws.explain_without_observed(expected):
  match expected:
    case None{}:
      {==}
    case Some{_x}:
      {==}
