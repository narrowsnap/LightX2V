from importlib import import_module

__version__ = "0.1.0"
__author__ = "LightX2V Contributors"
__license__ = "Apache 2.0"

import lightx2v_platform.set_ai_device

__all__ = [
    "__version__",
    "__author__",
    "__license__",
    "models",
    "common",
    "utils",
    "LightX2VPipeline",
]


def __getattr__(name):
    if name in {"common", "models", "utils"}:
        module = import_module(f"lightx2v.{name}")
        globals()[name] = module
        return module

    if name == "LightX2VPipeline":
        pipeline_cls = import_module("lightx2v.pipeline").LightX2VPipeline
        globals()[name] = pipeline_cls
        return pipeline_cls

    raise AttributeError(f"module 'lightx2v' has no attribute {name!r}")
