import importlib.util, random, unittest, sys, os
spec=importlib.util.spec_from_file_location("gen","tools/generate_seed_sql.py"); gen=importlib.util.module_from_spec(spec); spec.loader.exec_module(gen)
class T(unittest.TestCase):
    def pairs(self): return gen.parse_pairs(open("lib/engine/builtin_word_pairs.dart",encoding="utf-8").read())
    def ids(self, ps): return {(a,b): gen.stable_pair_id(gen.normalize_tr(a),gen.normalize_tr(b)) for a,b,_ in ps}
    def test_ids_independent_of_order(self):
        ps=self.pairs(); base=self.ids(ps); sh=ps[:]; random.Random(7).shuffle(sh); self.assertEqual(base,self.ids(sh))
    def test_insert_or_delete_does_not_shift_other_ids(self):
        ps=self.pairs(); base=self.ids(ps)
        added=[("Yeni","Çift","genel")]+ps; deleted=ps[1:]
        for variant in (added,deleted):
            now=self.ids(variant)
            for k,v in now.items():
                if k in base: self.assertEqual(base[k],v)
    def test_case_and_turkish_i_insensitive(self):
        self.assertEqual(gen.stable_pair_id(gen.normalize_tr("IŞIK"),gen.normalize_tr("Lamba")), gen.stable_pair_id(gen.normalize_tr("ışık"),gen.normalize_tr("lamba")))
        self.assertNotEqual(gen.normalize_tr("IRMAK"), gen.normalize_tr("irmak"))  # ırmak != irmak
        self.assertEqual(gen.normalize_tr("İzmir"), "izmir")
    def test_duplicate_pair_rejected(self):
        with self.assertRaises(ValueError): gen.validate_pairs([("Kahve","Çay","yemek"),("kahve","çay","yemek")])
    def test_same_word_rejected(self):
        with self.assertRaises(ValueError): gen.validate_pairs([("Çay","çay","yemek")])
    def test_sql_has_stable_and_legacy_ids(self):
        sql=gen.build_sql([("Kahve","Çay","yemek"),("Deniz","Göl","doga")])
        self.assertIn("sort_order, legacy_id",sql); self.assertIn("builtin_default:0001",sql); self.assertIn("BEGIN;",sql)
        self.assertNotIn("'UTF8';BEGIN",sql)
    def test_real_list_valid(self): gen.validate_pairs(self.pairs())
unittest.main(argv=["x"],verbosity=1)
