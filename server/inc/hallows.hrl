%%----------------------------------------------------
%  圣器
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_HALLOWS_VER, 3).  %% 角色圣器基础数据版本号
-define(HALLOWS_VER, 4).    %% 圣器基本数据版本号
-define(HALLOWS_SKILL_VER, 1).    %% 圣器基本数据版本号
-define(HALLOWS_LOOK_VER, 1).    %% 圣器数据版本号

-define(hallows_max_step, hallows_data:get_const(order_max)).    %% 圣器最大阶数
-define(hallows_max_skill, hallows_data:get_const(skill_max)).    %% 圣器最大阶数
-define(hallows_num, 5).   %% 当前圣器数量

-define(hallows_look_open_quest, 0).      %% 任务解锁
-define(hallows_look_open_item, 1).       %% 道具解锁
-define(hallows_look_open_special, 2).    %% 精英赛解锁

%% 角色无尽信息
-record(m_hallows, {
    ver = ?M_HALLOWS_VER
    ,hallows_list = []       %% 圣器列表 [#hallows{}]
    ,all_lv = 0              %% 共鸣等级
    ,attr_list = []          %% 共鸣属性加成
    ,quest_list = []         %% 任务信息
    ,look_list = []          %% 幻化列表 [#hallows_look{}]
    ,look_quest_list = [] %% 幻化任务信息
}).

-record(hallows,{
    ver = ?HALLOWS_VER        %% 版本号
    ,id = 0                   %% 圣器编号
    ,step = 0                 %% 当前阶数
    ,lucky = 0                %% 当前幸运值
    ,lucky_endtime = 0        %% 幸运值清零时间
    ,power = 0                %% 战力
    ,base_attr = []           %% 基本属性加成
    ,add_attr = []            %% 额外属性加成（综合其他部分）
    ,eqm = []                 %% 圣灵装备物品#item{}（弃用）
    ,skill = []               %% 圣技列表#hallows_skill{}
    ,seal = 0                 %% 已消耗圣印数量
    ,reward = []              %% 进阶奖励状态（先弃用）
    ,rebirth_loss = []        %% 重铸返还材料，每次消耗除金币外直接记录
    ,is_notice = 0            %% 是否已邮件提醒
    ,look_id = 0                 %% 幻化皮肤

    ,refine_lev = 0           %% 精炼等级
}).

-record(hallows_skill,{
    ver = ?HALLOWS_SKILL_VER  %% 圣技版本号
    ,pos = 0                  %% 圣技位置
    ,lev = 0                  %% 圣技等级
    ,skill_bid = 0            %% 圣技主技能
    ,attr = []                %% 技能加成
}).

-record(hallows_data,{
    id = 0
    ,step = 0
    ,name = <<>>
    ,attr = []
    ,loss = []
    ,max_lucky = 0
    ,clear_limit = 0
    ,clear_time = 0
    ,reward = []
    ,notice = <<>>
    ,open_desc = <<>>
    ,skill_order = []
}).

%% 任务数据
-record(hallows_quest_data, {
    id = 0              %% 任务ID
    ,hid = 0            %% 圣器编号
    ,items = []         %% 道具奖励
    ,progress = []      %% 任务要求
}).

-record(hallows_looks, {
    ver = ?HALLOWS_LOOK_VER
    ,id = 0
    ,endtime = 0      %% 结束时间
    ,eqm_hallows = 0   %% 幻化的神器
}).

-record(hallows_look_data, {
    id = 0
    ,name = <<>>
    ,attr = []
    ,is_item = ?hallows_look_open_quest
    ,time = 0
    ,loss = []
}).