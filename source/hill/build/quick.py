"""Only what you can touch and the plan: a few seconds. The pictures are left as they are."""
import finish; finish.finish = lambda *a, **k: None
import runpy, os; runpy.run_path(os.path.dirname(os.path.abspath(__file__)) + '/build.py', run_name='__main__')
