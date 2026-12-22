import runpy, sys
sys.argv[1:1] = ["retrykit"]
runpy.run_path(__file__.replace("probe_retrykit.py", "probe.py"), run_name="__main__")
