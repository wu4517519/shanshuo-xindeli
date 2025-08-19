%%----------------------------------------------------
%  共鸣石碑
%% @author lfl 240039421@qq.com
%%----------------------------------------------------

-define(m_resonate_ver, 2).      %% 版本号
-define(m_resonate_extract_ver, 1).      %% 版本号

-define(unlock_type_item, 1).      %% 道具解锁槽位
-define(unlock_type_gold, 2).      %% 钻石解锁槽位

%% 角色共鸣石碑信息
-record(m_resonate, {
    ver = ?m_resonate_ver
    ,lev = 1                %% 等级
    ,list = []              %% 石碑英雄布置信息 [{pos, id}]
    ,all_attr = []          %% 加成的所有属性
    ,cystal_lev = 1         %% 水晶等级
    ,item_count = 0         %% 道具解锁槽位次数
    ,gold_count = 0         %% 钻石解锁槽位次数
    ,res_list = [{1,0,0}]          %% 共鸣英雄信息（[{pos, partner_id, cool_time} | _]）

    ,ext = []               %% 杂项
}).

%% 角色共鸣石碑提炼信息
-record(m_resonate_extract, {
    ver = ?m_resonate_extract_ver
    ,start_time = 0             %% 本次提炼开始时间
    ,all_num = 0                %% 本次提炼总数
    ,do_num = 0                 %% 本次提炼已提炼完成总数
    ,get_num = 0                %% 本次已收取数量
    ,do_end_time = 0            %% 当前提炼结束时间戳
    ,items = []                 %% 提炼池剩余英雄经验
    ,is_point = 1               %% 当前是否要红点
}).