"""Build the delivered LaTeX source without overwriting editorial revisions."""
from pathlib import Path
import subprocess
root = Path(__file__).resolve().parent.parent
subprocess.run(['tectonic', '-X', 'compile', str(root / 'paper/ARC-Explorer.tex')], check=True)
