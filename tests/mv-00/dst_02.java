
import json_model.*;
import java.util.Map;
import java.util.Set;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Iterator;
import java.util.regex.Pattern;
import java.util.regex.Matcher;

@SuppressWarnings("unchecked")
public class dst_02 extends ModelChecker
{
    static public final String VERSION = "2";

    public Map<String, Checker> dst_02_map_pmap;

    public boolean json_model_1(Object val, Path path, Report rep)
    {
        boolean res;
        if (json.isObject(val))
        {
            res = true;
            long compats_0 = 0x3f;
            long shared_must_0 = 0;
            long must_0_0 = 0;
            long must_1_0 = 0;
            long must_2_0 = 0;
            long must_3_0 = 0;
            long must_4_0 = 0;
            long must_5_0 = 0;
            Iterator<String> prop_0_loop = json.objectIterator(val);
            while (prop_0_loop.hasNext())
            {
                String prop_0 = prop_0_loop.next();
                Object pval_0 = json.objectValue(val, prop_0);
                if (prop_0.compareTo("a") == 0)
                {
                    res = json.isInteger(pval_0) && json.asLong(pval_0) >= 1;
                    shared_must_0 += 1;
                }
                else if (prop_0.compareTo("b") == 0)
                {
                    res = json.isInteger(pval_0) && json.asLong(pval_0) >= 0;
                    compats_0 &= 0x7;
                    must_0_0 += 1;
                    must_1_0 += 1;
                    must_2_0 += 1;
                }
                else if (prop_0.compareTo("c") == 0)
                {
                    res = json.isInteger(pval_0) && json.asLong(pval_0) >= 0;
                    compats_0 &= 0x38;
                    must_3_0 += 1;
                    must_4_0 += 1;
                    must_5_0 += 1;
                }
                else if (prop_0.compareTo("d") == 0)
                {
                    res = json.isBoolean(pval_0);
                    compats_0 &= 0x9;
                    must_0_0 += 1;
                    must_3_0 += 1;
                }
                else if (prop_0.compareTo("e") == 0)
                {
                    res = json.isBoolean(pval_0);
                    compats_0 &= 0x12;
                    must_1_0 += 1;
                    must_4_0 += 1;
                }
                else if (prop_0.compareTo("f") == 0)
                {
                    res = json.isBoolean(pval_0);
                    compats_0 &= 0x24;
                    must_2_0 += 1;
                    must_5_0 += 1;
                }
                else
                    res = false;
                if (compats_0 == 0x0)
                    res = false;
                if (! res)
                    break;
            }
            if (res)
                res = shared_must_0 == 1 && ((compats_0 & 0x1) != 0 && must_0_0 == 2 || (compats_0 & 0x2) != 0 && must_1_0 == 2 || (compats_0 & 0x4) != 0 && must_2_0 == 2 || (compats_0 & 0x8) != 0 && must_3_0 == 2 || (compats_0 & 0x10) != 0 && must_4_0 == 2 || (compats_0 & 0x20) != 0 && must_5_0 == 2);
        }
        else
            res = false;
        return res;
    }


    public void init(JSON json)
    {
        if (!initialized)
        {
            try {
            dst_02_map_pmap = new HashMap<String, Checker>();
            dst_02_map_pmap.put("", new Checker() { public boolean call(Object o, Path p, Report r) { return json_model_1(o, p, r);} });
                super.init(json);
            }
            catch (Exception e) {
                throw new Error("cannot initialized model checker: " + e);
            }
        }
    }

    public void free()
    {
        if (initialized)
        {
            super.free();
            dst_02_map_pmap = null;
        }
    }

    public Checker get(String name)
    {
        return dst_02_map_pmap.get(name);
    }

    public Set<String> models()
    {
        return dst_02_map_pmap.keySet();
    }

    static public void main(String[] args) throws Exception
    {
        ModelChecker checker = new dst_02();
        Main.main("dst_02", checker, VERSION, args);
    }
}
