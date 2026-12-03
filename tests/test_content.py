import json, pathlib, unittest
class Content(unittest.TestCase):
    def test_projects(self):
        d=json.loads(pathlib.Path('public/content.json').read_text())
        self.assertEqual(len(d['projects']),5)
        self.assertEqual(d['email'],'dugutarithishkumar@gmail.com')
        self.assertEqual(sum(p['placement']=='Featured' for p in d['projects']),3)
    def test_assets(self):
        for f in ('profile.webp','resume.pdf','cv.pdf','resume.docx','cv.docx'):
            self.assertGreater(pathlib.Path('public/assets',f).stat().st_size,0)
