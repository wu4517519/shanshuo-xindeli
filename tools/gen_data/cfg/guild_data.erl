%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = guild_data
        ,lua_name = guild_data
        ,desc = "公会配置数据"
        ,source = "guild_data.xml"
        ,target = "guild_data.erl"
        ,inc = ["common.hrl", "guild.hrl"]
        ,callback = [
            {list_position, cb_fun, handle, {list, ["职位"]}}
            ,{get_position, cb_fun, handle, {get_record, ["职位"], id, guild_position, all}}
            ,{{get_position_num,0}, cb_fun, handle, {get_tuple, ["职位人数"], [id, lev], num}}
            ,{{get_limit_id, 0}, cb_fun, handle, {get_fun, ["权限"], "get_limit_id(~ts) -> ~ts; %% ~ts", [flag, id, name]}}
            ,{{get, undefined}, cb_fun, handle, {get_record, ["等级"], lev, guild_data, all}}
            ,{get_donate, cb_fun, handle, {get_record, ["捐献"], id, new_map, all}}
            ,{donate_box, cb_fun, handle, {get_record, ["捐献进度宝箱"], id, new_map, all}}
            ,{donate_boxes, cb_fun, handle, {tuple_list, ["捐献进度宝箱"], id, false}}
            ,{mem_red_packet, cb_fun, handle, {get_record, ["成员红包"], id, new_map, all}}
            ,{{charge, undefined}, cb_fun, handle, {get_tuple, ["成员红包"], charge_id, [id, type]}}
            ,{get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~s", [key,val,desc]}}
        ]
        ,callback_cli = [
            {position, cb_fun_lua, handle, {key_val, ["职位"], [id], all}}
            ,{donate,cb_fun_lua, handle, {key_val, ["捐献"], [id], all}}
            ,{post,cb_fun_lua, handle, {key_val, ["职位人数"], [id, lev], [num]}}
            ,{guild_lev,cb_fun_lua, handle, {key_val, ["等级"], [lev], all}}
            ,{sign, cb_fun_lua, handle, {list_val, ["创建宣言"], [sign]}}
            ,{const,cb_fun_lua, handle, {key_val, ["常量配置"], [key], all}}
            ,{donate_box, cb_fun_lua, handle, {key_val, ["捐献进度宝箱"], [id], [box_val,rewards,effect_id]}}
            ,{guild_red_bag, cb_fun_lua, handle, {key_val, ["成员红包"], [id], all}}
			,{guild_scene_icon, cb_fun_lua, handle, {key_val, ["场景图标"], [type], all}}

        ]
        ,callback_json = [
            {position, cb_fun_json, handle, {key_val, ["职位"], [id], all}}
            ,{donate,cb_fun_json, handle, {key_val, ["捐献"], [id], all}}
            ,{post,cb_fun_json, handle, {key_val, ["职位人数"], [id, lev], [num]}}
            ,{guild_lev,cb_fun_json, handle, {key_val, ["等级"], [lev], all}}
            ,{sign, cb_fun_json, handle, {list_val, ["创建宣言"], [sign]}}
            ,{const,cb_fun_json, handle, {key_val, ["常量配置"], [key], all}}
            ,{donate_box, cb_fun_json, handle, {key_val, ["捐献进度宝箱"], [id], [box_val,rewards,effect_id]}}
            ,{guild_red_bag, cb_fun_json, handle, {key_val, ["成员红包"], [id], all}}

        ]
        ,sheet = [
            {["职位"], [
                    #f_column{type = int, name = id, desc = "ID", primary = true, mod = all}
                    ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                    ,#f_column{type = term, name = limit, desc = "权限", mod = all}
                ]}
            ,{["职位人数"], [
                    #f_column{type = int, name = id, desc = "ID", mod = all}
                    ,#f_column{type = int, name = lev, desc = "等级", mod = all}
                    ,#f_column{type = int, name = num, desc = "数量", mod = all}
                ]}
            ,{["权限"], [
                    #f_column{type = int, name = id, desc = "ID", primary = true, mod = all}
                    ,#f_column{type = str, name = name, desc = "名称", mod = all}
                    ,#f_column{type = atom, name = flag, desc = "标志", mod = all}
                ]}
            ,{["等级"], [
                    #f_column{type = int, name = lev, desc = "等级", primary = true, mod = all}
                    ,#f_column{type = int, name = exp, desc = "升级经验", mod = all}
                    ,#f_column{type = int, name = num, desc = "联盟人数", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "等级描述", mod = client}
                    ,#f_column{type = int, name = maintain, desc = "维护经验"}
                ]}
            ,{["捐献"], [
                    #f_column{type = int, name = id, desc = "ID", primary = true, mod = all}
                    ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                    ,#f_column{type = term, name = loss, desc = "消耗", comment = "{Bid,Num}", mod = all}
                    ,#f_column{type = term, name = gain, desc = "获得", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
             ]}
            ,{["创建宣言"], [
                    #f_column{type = bstr, name = sign, desc = "宣言", mod = all}
                ]}
            ,{["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = client}
                ]}
            ,{["捐献进度宝箱"], [
                  #f_column{type = int, name = id, desc = "ID", primary = true}
                  ,#f_column{type = int, name = box_val, desc = "联盟经验值"}
                  ,#f_column{type = term, name = rewards, desc = "宝箱奖励"}
                  ,#f_column{type = int, name = effect_id, desc = "宝箱品质"}
            ]}
            ,{["成员红包"], [
                  #f_column{desc = "ID", type = int, name = id, primary = true, mod = all}
                  ,#f_column{desc = "名称", type = bstr, name = name, mod = all}
                  ,#f_column{desc = "红包类型", type = int, name = type, mod = all}
                  ,#f_column{desc = "充值ID", type = int, name = charge_id, mod = all}
                  ,#f_column{desc = "发放道具消耗", type = term, name = loss_item, comment = "{Bid, Num}", mod = all}
                  ,#f_column{desc = "发放资产消耗", type = term, name = loss_assets, comment = "{Bid, Num}", mod = all}
                  ,#f_column{desc = "总额度", type = int, name = val, mod = all}
                  ,#f_column{desc = "发放数量", type = int, name = num, mod = all}
                  ,#f_column{type = atom, name = assets, desc = "资产标识", mod = all}
                  ,#f_column{type = int, name = price, desc = "价值", mod = all}
                  ,#f_column{type = bstr, name = desc, desc = "红包描述", mod = client}
                  ,#f_column{type = bstr, name = msg, desc = "红包寄语", mod = client}
                  ,#f_column{type = bstr, name = res_name, desc = "红包图标资源", mod = client}
                  ,#f_column{desc = "每日限发数量", type = int, name = limit, mod = all}
                  ,#f_column{desc = "获得奖励", type = term, name = reward, mod = all}
            ]}
            ,{["场景图标"], [
				#f_column{type = str, name = name, desc = "名字", mod = all}
                ,#f_column{type = int, name = type, desc = "类型", mod = all}
				,#f_column{type = str, name = icon, desc = "icon", mod = all}
				,#f_column{type = term, name = pos, desc = "位置", mod = all}
                ,#f_column{type = int, name = res_type, desc = "资源类型", mod = all}
            ]}
        ]
    }.
