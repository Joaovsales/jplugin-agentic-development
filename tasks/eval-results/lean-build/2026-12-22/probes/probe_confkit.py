import runpy, sys
sys.argv[1:1] = ["confkit"]
runpy.run_path(__file__.replace("probe_confkit.py", "probe.py"), run_name="__main__")
