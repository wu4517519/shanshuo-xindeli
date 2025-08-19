%%----------------------------------------------------
%% GM相关数据结构
%% 
%% @author yeahoo2000@gmail.com
%% @doc
%%----------------------------------------------------

%% GM命令
-record(gm_cmd, {
        %% 命令字符(可用中文)
        cmd = ""        :: string()
        %% 参数格式
        ,args = []      :: list()
        %% 说明
        ,desc = ""      :: string()
        %% 命令处理
        ,do             :: function()
    }
).

%% 变身GM命令
-record(gm_data, {
        id = 0          :: non_neg_integer()
        %% 角色
        ,lev = 0                         :: non_neg_integer()  %% 等级
        ,classes = 0                    :: non_neg_integer()  %% 职业
        ,skill_lev = 0                  :: non_neg_integer()  %% 角色技能等级
        ,eqm = []                       :: list()             %% 装备信息 [{BaseId, Enchant, StoneList, PolishList}...]  StoneList::[BaseId...]   PolishList::[{Id, AttrName, Star, Val}...]

        ,pet_lev = 0                    :: non_neg_integer()  %% 宠物等级
    }
).
