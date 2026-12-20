# The empty, absent, interrupted and rejected cases reduce without any IO.
import Base
import ../laws/IsolatedActions.bend as Laws

def Laws.no_arguments(_name):
  {==}

def Laws.no_target(_parts, _path, _docs):
  {==}

def Laws.failed_exit(_text):
  {==}

def Laws.interrupted(_text, _source):
  {==}
