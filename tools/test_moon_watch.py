#!/usr/bin/env python3
"""Tests for tools/moon_watch.py. Run: python3 tools/test_moon_watch.py
Uses saved copies of the real MUIS 2025 and 2026 announcements in testdata/moonwatch/."""
import datetime as dt
import json
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import moon_watch as mw  # noqa: E402

FX = pathlib.Path(__file__).resolve().parent.parent / 'testdata' / 'moonwatch'
RSS = (FX / 'muis-rss.xml').read_text()
PAGE = (FX / 'announcement-by-mufti-for-the-month-of-ramadan-1447h-2026-for-singapore.txt').read_text()
EXPECT = {'event': '1_ramadan', 'hijri_year': 1447, 'authority': 'MUIS', 'country': 'SG', 'date': '2026-02-19',
          'status': 'expected', 'basis': 'hisab', 'source_url': 'https://example.com/x', 'announced_at': None}


def getter(pages):
    def get(url, timeout=0):
        if url not in pages:
            raise OSError('down ' + url)
        return pages[url]
    return get


def sg_get(page=PAGE, rss=RSS):
    return getter({'https://www.muis.gov.sg/resources/media-releases/rss.xml': rss,
                   'https://www.muis.gov.sg/resources/media-releases/announcement-by-mufti-for-the-month-of-ramadan-1447h-2026-for-singapore': page})


class Watch(unittest.TestCase):
    def test_parses_real_wording(self):
        self.assertEqual(mw.parse_date_for(PAGE, '1_ramadan'), dt.date(2026, 2, 19))
        self.assertIsNone(mw.parse_date_for(PAGE, '1_syawal'))
        old = (FX / 'announcement-by-mufti-beginning-of-ramadan-2025-muslims-in-singapore.txt').read_text()
        self.assertEqual(mw.parse_date_for(old, '1_ramadan'), dt.date(2025, 3, 2))

    def test_malay_wording(self):
        self.assertEqual(mw.parse_date_for('awal Ramadan 1447H/2026 jatuh pada Khamis, 19 Februari 2026', '1_ramadan'), dt.date(2026, 2, 19))

    def test_two_dates_in_one_text_holds(self):
        with self.assertRaises(mw.Hold):
            mw.parse_date_for('first day of Ramadan falls on 19 February 2026. first day of Ramadan falls on 20 February 2026.', '1_ramadan')

    def test_singapore_confirmed(self):
        hits = mw.decide('MUIS', '1_ramadan', dt.date(2026, 2, 19), sg_get())
        self.assertEqual(hits[0]['date'], dt.date(2026, 2, 19))

    def test_date_too_far_from_expected_is_ignored(self):
        self.assertEqual(mw.decide('MUIS', '1_ramadan', dt.date(2026, 2, 25), sg_get()), [])

    def test_page_disagreeing_with_feed_holds(self):
        bad = PAGE.replace('19 February 2026', '20 February 2026')
        with self.assertRaises(mw.Hold):
            mw.decide('MUIS', '1_ramadan', dt.date(2026, 2, 19), sg_get(page=bad))

    def test_feed_down_means_nothing_happens(self):
        with self.assertRaises(OSError):
            mw.decide('MUIS', '1_ramadan', dt.date(2026, 2, 19), getter({}))

    def test_other_authorities_need_two_sources(self):
        cfg = {'sources': {'JAKIM': {'need': 2, 'sources': [
            {'name': 'A', 'url': 'https://a.example/', 'must_mention': ['Malaysia']},
            {'name': 'B', 'url': 'https://b.example/', 'must_mention': ['Malaysia']}]}}}
        text = lambda d: f'<p>Malaysia: first day of Ramadan falls on Thursday, {d} February 2026</p>'
        orig = mw.CFG
        with tempfile.TemporaryDirectory() as t:
            p = pathlib.Path(t) / 'c.json'
            p.write_text(json.dumps(cfg))
            mw.CFG = p
            try:
                exp = dt.date(2026, 2, 19)
                self.assertEqual(len(mw.decide('JAKIM', '1_ramadan', exp, getter({'https://a.example/': text(19), 'https://b.example/': text(19)}))), 2)
                with self.assertRaises(mw.Hold):  # only one source
                    mw.decide('JAKIM', '1_ramadan', exp, getter({'https://a.example/': text(19)}))
                with self.assertRaises(mw.Hold):  # disagree
                    mw.decide('JAKIM', '1_ramadan', exp, getter({'https://a.example/': text(19), 'https://b.example/': text(20)}))
                self.assertEqual(mw.decide('JAKIM', '1_ramadan', exp, getter({})), [])  # nothing yet
                other = '<p>Saudi Arabia: first day of Ramadan falls on Thursday, 19 February 2026</p>'
                self.assertEqual(mw.decide('JAKIM', '1_ramadan', exp, getter({'https://a.example/': other, 'https://b.example/': other})), [])  # another country never counts
            finally:
                mw.CFG = orig

    def test_only_near_the_sighting_evening(self):
        cal = {'announcements': [EXPECT]}
        sgt = lambda s: dt.datetime.fromisoformat(s).astimezone(mw.SGT)
        self.assertEqual(len(mw.expected_events(cal, sgt('2026-02-17T19:00:00+08:00'))), 1)
        self.assertEqual(len(mw.expected_events(cal, sgt('2026-01-10T19:00:00+08:00'))), 0)
        self.assertEqual(len(mw.expected_events(cal, sgt('2026-02-19T12:00:00+08:00'))), 0)

    def test_others_still_watched_after_muis_announced(self):
        done = dict(EXPECT, status='announced')
        near = mw.expected_events({'announcements': [done]}, dt.datetime.fromisoformat('2026-02-17T21:00:00+08:00'))
        self.assertEqual(len(near), 1)

    def test_record_replaces_the_expectation(self):
        cal = {'announcements': [dict(EXPECT)]}
        now = dt.datetime.fromisoformat('2026-02-17T20:00:00+08:00')
        d, year = mw.record(cal, 'MUIS', 'SG', '1_ramadan', 1447, [{'date': dt.date(2026, 2, 19), 'url': 'https://www.muis.gov.sg/x'}], now)
        self.assertEqual([(a['status'], a['date']) for a in cal['announcements']], [('announced', '2026-02-19')])
        self.assertTrue(mw.already_announced(cal, 'MUIS', '1_ramadan', 1447))

    def run_main(self, now, get):
        with tempfile.TemporaryDirectory() as tmp:
            cal = pathlib.Path(tmp) / 'calendar.json'
            cal.write_text(json.dumps({'announcements': [dict(EXPECT)]}))
            out = pathlib.Path(tmp) / 'out.json'
            orig = mw.CAL
            mw.CAL = cal
            try:
                code = mw.main(['--apply', '--now', now, '--json-out', str(out)], get_override=get)
                return code, json.loads(out.read_text()), json.loads(cal.read_text())
            finally:
                mw.CAL = orig

    def test_end_to_end_confirms_and_writes(self):
        code, res, cal = self.run_main('2026-02-17T20:00:00+08:00', sg_get())
        self.assertEqual(code, 0)
        self.assertEqual(res['sent'][0]['date'], '2026-02-19')
        self.assertEqual(cal['announcements'][0]['status'], 'announced')

    def test_end_to_end_late_with_nothing_found_holds(self):
        code, res, cal = self.run_main('2026-02-17T23:45:00+08:00', getter({}))
        self.assertEqual(code, 3)
        self.assertEqual(cal['announcements'][0]['status'], 'expected')


if __name__ == '__main__':
    unittest.main()
