%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(stronger_recommend_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = stronger_recommend_data
        ,lua_name = stronger_recommend_data
        ,desc = "新版我要变强数据配置"
        ,source = "stronger_recommend_data.xml"
        ,target = "stronger_recommend_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {stronger_recommend_data, cb_fun_lua, handle, {key_val, ["推荐战力"], [lev], all}}
            ,{stronger_recommend_constant, cb_fun_lua, handle, {key_val, ["常量"], [label], all}}
            ,{stronger_single_recommend, cb_fun_lua, handle, {key_val, ["推荐单项"], [id], all}}
            
        ]
        ,sheet = [
            {["推荐战力"], [						
                    #f_column{type = int, name = lev, desc = "等级", mod = client}
                    ,#f_column{type = int, name = reccommend_power, desc = "推荐战力", mod = client}
                    ,#f_column{type = int, name = hero_stronger_1, desc = "英雄等级", mod = client}
                    ,#f_column{type = int, name = hero_stronger_2, desc = "英雄星级", mod = client}
                    ,#f_column{type = int, name = hero_stronger_3, desc = "宝物等级", mod = client}
                    ,#f_column{type = int, name = hero_stronger_4, desc = "宝物阶数", mod = client}
                    ,#f_column{type = int, name = hero_stronger_5, desc = "装备星级", mod = client}
                    ,#f_column{type = int, name = hero_stronger_6, desc = "装备强化数", mod = client}
                    ,#f_column{type = int, name = hero_stronger_7, desc = "英雄觉醒", mod = client}
                    ,#f_column{type = int, name = hero_stronger_8, desc = "英雄神器", mod = client}
                ]}
            ,{["常量"], [
                #f_column{type = atom, name = label, desc = "常量名", mod = all}
                ,#f_column{type = term, name = val, desc = "常量值",add_list_sign=false,mod = all}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
            ]}
            ,{["推荐单项"], [
                #f_column{type = int, name = id, desc = "ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "名字",mod = all}
                ,#f_column{type = bstr, name = icon, desc = "图标", mod = all}
                ,#f_column{type = bstr, name = find_id, desc = "跳转", mod = all}
            ]}
        ]
    }.
