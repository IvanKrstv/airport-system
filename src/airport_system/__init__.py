import sys
from pathlib import Path


def main() -> None:
    """Start the Streamlit app (same as `streamlit run src/airport_system/main.py`)."""
    from streamlit.web import cli as stcli

    app = Path(__file__).with_name("main.py")
    sys.argv = ["streamlit", "run", str(app), *sys.argv[1:]]
    sys.exit(stcli.main())
