import importlib.util,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('release',Path(__file__).parents[2]/'Tools/build_release.py')
release=importlib.util.module_from_spec(spec);spec.loader.exec_module(release)
class PublishTests(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name)
  self.old=self.root/'dist';self.old.mkdir();(self.old/'build-info.json').write_text('old')
  self.new=self.root/'stage';self.new.mkdir();(self.new/'build-info.json').write_text('new')
  self.previous=self.root/'previous'
 def tearDown(self):self.tmp.cleanup()
 def testValidatedReplacement(self):
  release.publish(self.new,self.old,self.previous)
  self.assertEqual((self.old/'build-info.json').read_text(),'new');self.assertFalse(self.previous.exists())
 def testFailedRenameRestoresPrevious(self):
  rename=release.os.rename
  def fail(source,target):
   if source==self.new:raise OSError('simulated full disk')
   rename(source,target)
  with patch.object(release.os,'rename',side_effect=fail):
   with self.assertRaises(OSError):release.publish(self.new,self.old,self.previous)
  self.assertEqual((self.old/'build-info.json').read_text(),'old')
 def testUnknownDistFileIsPreserved(self):
  (self.old/'user-backup.json').write_text('keep')
  with self.assertRaises(RuntimeError):release.publish(self.new,self.old,self.previous)
  self.assertEqual((self.old/'user-backup.json').read_text(),'keep')
if __name__=='__main__':unittest.main()
