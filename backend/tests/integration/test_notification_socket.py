import sys
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from starlette.websockets import WebSocketDisconnect

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from app.application import create_app
from app.core.security import create_access_token
from app.db.base import Base
from app.modules.users.model import UserDB


class NotificationSocketTests(unittest.TestCase):
    def setUp(self):
        engine = create_engine(
            "sqlite://",
            connect_args={"check_same_thread": False},
            poolclass=StaticPool,
        )
        self.addCleanup(engine.dispose)
        Base.metadata.create_all(engine)
        sessions = sessionmaker(bind=engine)
        with sessions() as db:
            owner = UserDB(username="owner", hashed_password="unused")
            other = UserDB(username="other", hashed_password="unused")
            db.add_all([owner, other])
            db.commit()
            self.owner_id = owner.id
            self.other_id = other.id

        session_patch = patch("app.modules.notifications.router.SessionLocal", sessions)
        session_patch.start()
        self.addCleanup(session_patch.stop)
        self.client = TestClient(create_app())

    def test_notification_socket_accepts_the_owner_token(self):
        token = create_access_token({"sub": str(self.owner_id)})
        with self.client.websocket_connect(f"/ws/notifications/{self.owner_id}") as socket:
            socket.send_text(token)
            self.assertEqual(socket.receive_json(), {"type": "READY"})

    def test_notification_socket_rejects_missing_or_wrong_owner_token(self):
        other_token = create_access_token({"sub": str(self.other_id)})
        for token in ("", other_token):
            with self.subTest(token_is_present=bool(token)):
                with self.client.websocket_connect(f"/ws/notifications/{self.owner_id}") as socket:
                    socket.send_text(token)
                    with self.assertRaises(WebSocketDisconnect) as error:
                        socket.receive_json()
                    self.assertEqual(error.exception.code, 1008)

    def test_recipe_socket_requires_a_numeric_recipe_id(self):
        with self.assertRaises(WebSocketDisconnect) as error:
            with self.client.websocket_connect("/ws/recipes/not-a-recipe"):
                self.fail("The public recipe socket accepted a non-numeric recipe ID")
        self.assertEqual(error.exception.code, 1008)


if __name__ == "__main__":
    unittest.main()
