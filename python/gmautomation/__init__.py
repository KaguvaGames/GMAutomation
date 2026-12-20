"""GMAutomation: look into a running GameMaker game and play it, for tests and AI assistants. Only Python's own library
is needed. Start with docs/GUIDE.md, or: python -m gmautomation --help"""
from .game import Failed, Game, Instance, More, Ref
from .launch import attach, launch
from .wire import AutomationError, GameGone, Refused

__version__ = "1.0.0"
__all__ = ["launch", "attach", "Game", "Failed", "AutomationError", "GameGone", "Refused", "Instance", "Ref", "More"]
