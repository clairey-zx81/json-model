
import json_model.*;
import java.util.Map;
import java.util.Set;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Iterator;
import java.util.regex.Pattern;
import java.util.regex.Matcher;

@SuppressWarnings("unchecked")
public class dst_00 extends ModelChecker
{
    static public final String VERSION = "2";

    public Map<String, Checker> dst_00_map_pmap;

    public boolean json_model_1(Object val, Path path, Report rep)
    {
        boolean res;
        if (json.isObject(val))
        {
            res = true;
            long compats_0 = 0x3;
            long shared_must_0 = 0;
            long must_0_0 = 0;
            long must_1_0 = 0;
            Iterator<String> prop_0_loop = json.objectIterator(val);
            while (prop_0_loop.hasNext())
            {
                String prop_0 = prop_0_loop.next();
                Object pval_0 = json.objectValue(val, prop_0);
                if (prop_0.compareTo("a") == 0)
                {
                    res = json.isInteger(pval_0) && json.asLong(pval_0) >= 0;
                    shared_must_0 += 1;
                }
                else if (prop_0.compareTo("b") == 0)
                {
                    res = json.isInteger(pval_0) && json.asLong(pval_0) >= 1;
                    compats_0 &= 0x1;
                    must_0_0 += 1;
                }
                else if (prop_0.compareTo("c") == 0)
                {
                    res = json.isString(pval_0);
                    compats_0 &= 0x2;
                    must_1_0 += 1;
                }
                else
                    res = false;
                if (compats_0 == 0x0)
                    res = false;
                if (! res)
                    break;
            }
            if (res)
                res = shared_must_0 == 1 && ((compats_0 & 0x1) != 0 && must_0_0 == 1 || (compats_0 & 0x2) != 0 && must_1_0 == 1);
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
            dst_00_map_pmap = new HashMap<String, Checker>();
            dst_00_map_pmap.put("", new Checker() { public boolean call(Object o, Path p, Report r) { return json_model_1(o, p, r);} });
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
            dst_00_map_pmap = null;
        }
    }

    public Checker get(String name)
    {
        return dst_00_map_pmap.get(name);
    }

    public Set<String> models()
    {
        return dst_00_map_pmap.keySet();
    }

    static public void main(String[] args) throws Exception
    {
        ModelChecker checker = new dst_00();
        Main.main("dst_00", checker, VERSION, args);
    }
}
