import asyncio
import hashlib
import json
import sqlite3
import unittest
from unittest.mock import patch
import pairing
import reborn_auth as auth

class Socket:
    def __init__(self, inputs=()):
        self.inputs=iter(inputs)
        self.sent=[]
    async def send(self, payload):
        self.sent.append(json.loads(payload))
    async def recv(self):
        return json.dumps(next(self.inputs,{}))

class AuthTests(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(":memory:")
        self.db.executescript(auth.SCHEMA)
        auth.recent.clear()
        auth.daily.clear()
        auth.by_number.clear()
        pairing.pending.clear()
        self.config=("AC"+"1"*32,"TOKEN","VA"+"2"*32,"pepper"*8)

    def call(self,hello,inputs=()):
        ws=Socket(inputs)
        asyncio.run(auth.handle(ws,hello,self.db))
        return ws.sent

    def test_google_wait_then_approved_once_and_reuse(self):
        proof="a"*64
        key=hashlib.sha256(proof.encode()).hexdigest()
        self.assertEqual(self.call({"reborn_auth":"google","proof":proof})[-1]["status"],"waiting")
        state=pairing.begin(key)
        self.assertTrue(pairing.approve(key,state,"verified-google-user"))
        first=self.call({"reborn_auth":"google","proof":proof})[-1]
        self.assertEqual(first["provider"],"google")
        self.assertEqual(len(first["account_id"]),24)
        self.assertEqual(self.call({"reborn_auth":"google","proof":proof})[-1]["status"],"waiting")
        state=pairing.begin(key)
        self.assertTrue(pairing.approve(key,state,"verified-google-user"))
        self.assertEqual(self.call({"reborn_auth":"google","proof":proof})[-1]["account_id"],first["account_id"])

    def test_phone_unconfigured_and_invalid(self):
        with patch.object(auth,"phone_config",return_value=None):
            self.assertEqual(self.call({"reborn_auth":"phone","number":"+97612345678"})[-1]["status"],"error")
        with patch.object(auth,"phone_config",return_value=self.config),patch.object(auth,"provider_call") as service:
            self.assertEqual(self.call({"reborn_auth":"phone","number":"+10000000000"})[-1]["status"],"error")
            service.assert_not_called()

    def test_phone_approved_stable_private_and_bound_to_sid(self):
        number="+97612345678"
        check_sid="VE"+"3"*32
        with patch.object(auth,"phone_config",return_value=self.config),patch.object(auth,"provider_call",side_effect=[{"sid":check_sid,"status":"pending"},{"status":"pending"},{"status":"approved","to":number}]) as service:
            responses=self.call({"reborn_auth":"phone","number":number},[{"code":"111111"},{"code":"222222"}])
        self.assertEqual([x["status"] for x in responses],["needs_code","retry","verified"])
        self.assertEqual(service.call_args_list[-1].args[2],{"VerificationSid":check_sid,"Code":"222222"})
        row=self.db.execute("SELECT provider,subject_hash,account_id FROM reborn_accounts").fetchone()
        self.assertEqual(row[0],"phone")
        self.assertNotIn(number,str(row))
        self.assertEqual(row[2],responses[-1]["account_id"])
        self.assertEqual(auth.create_identity(self.db,"phone",auth.phone_subject(number,self.config[3])),row[2])
        with patch.object(auth,"phone_config",return_value=self.config),patch.object(auth,"provider_call") as blocked:
            self.assertEqual(self.call({"reborn_auth":"phone","number":number})[-1]["status"],"error")
            blocked.assert_not_called()

    def test_wrong_number_and_attempt_limit(self):
        number="+97612345678"
        with patch.object(auth,"phone_config",return_value=self.config),patch.object(auth,"provider_call",side_effect=[{"sid":"VE"+"4"*32,"status":"pending"}]+[{"status":"approved","to":"+97687654321"}]*3):
            responses=self.call({"reborn_auth":"phone","number":number},[{"code":"111111"}]*3)
        self.assertEqual(responses[-1]["status"],"error")
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM reborn_accounts").fetchone()[0],0)

    def test_budget_and_provider_separation(self):
        self.assertTrue(auth.allow_send("phone",now=100))
        self.assertFalse(auth.allow_send("phone",now=130))
        for i in range(4):
            self.assertTrue(auth.allow_send(str(i),now=130))
        self.assertFalse(auth.allow_send("overflow",now=130))
        self.assertNotEqual(auth.create_identity(self.db,"google","same"),auth.create_identity(self.db,"phone","same"))

if __name__=="__main__":
    unittest.main(verbosity=2)
