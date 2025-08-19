%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%% 神器头文件
%%% @end
%%% Created : 23. 十二月 2017 11:00
%%%-------------------------------------------------------------------

-ifndef(ARTIFACT_H_H).
-define(ARTIFACT_H_H, 1).

-include("common.hrl").

-define(M_ARTIFACT_VER, 1).

-define(ARTIFACT_SUMMON_TYPE_COMMON, 1).   %% 普通铸造
-define(ARTIFACT_SUMMON_TYPE_SENIOR, 2).   %% 高级铸造

-define(ARTIFACT_SUMMON_GROUP_COMMON, 1).  %% 对应召唤表里面的类型
-define(ARTIFACT_SUMMON_GROUP_COMMON_TEN, 2).  %% 对应召唤表里面的类型
-define(ARTIFACT_SUMMON_GROUP_SENIOR, 3).  %% 对应召唤表里面的类型
-define(ARTIFACT_SUMMON_GROUP_SENIOR_TEN, 4).  %% 对应召唤表里面的类型

-define(ARTIFACT_SUMMON_RESULT_TYPE_ARTIFACT, 1).   %% 铸造的结果 神器
-define(ARTIFACT_SUMMON_RESULT_TYPE_ITEM, 2).   %% 铸造的结果 物品

-define(PARTNER_ARTIFACT_VER, 1).   %% 神器版本号

-define(decompose_artifact, 1).   %% 神器分解
-define(decompose_artifact_chip, 2).   %% 碎片分解

-record(summon_artifact, {
    rare_type
    ,id
    ,artifact_id
    ,number
    ,weight
    ,limit_lev
}).

-record(artifact_base_data, {bid ,name ,artifact_quality ,chip_id, chip_num
,skill = 0, init_star = 0}).


-record(artifact_strength_data,{
    artifact_quality
    ,lev
    ,base_attr = []
    ,limit_star = 0
    ,strength_items = []
    ,limit_break = 0
    ,break_items = []
}).

-record(artifact_starup_data,{
    artifact_quality = 0
    ,star = 0
    ,chip_num = 0
    ,attr_added = []
    ,need_lev = 0
}).

-record(m_artifact_summon, {
    var = ?M_ARTIFACT_VER       %% 版本号
    ,common_start_time = 0      %% 普通召唤免费开始时间
    ,senior_start_time = 0      %% 高级召唤免费开启时间
    ,common_count = 0           %% 普通十连抽次数
    ,senior_count = 0           %% 高级十连抽次数
    ,count_of_last_common_hit = []     %% 普通铸造中第几次抽中该组
    ,count_of_last_senior_hit = []     %% 高级铸造中第几次抽中该组
}).

%% 伙伴神器
-record(partner_artifact, {
    ver = ?PARTNER_ARTIFACT_VER,
    id = 0,
    bid = 0,
    partner_bid = 0,          %% 归属哪个伙伴
    quality = 0,                 %% 品质, 三个颜色
    star = 0,
    skills = [],
    strength_lev = 0,        %% 强化等级
    power = 0,
    is_break = ?false,             %% 是否突破  1 表示突破
    attr = []
}).


%%% .....................协议
-record(artifact_info_p, {
    artifact_id = 0
    ,artifact_bid = 0
    ,strength_lev = 0
    ,star = 0
    ,quality = 0
    ,partner_bid = 0
    ,power = 0
    ,skill_bid = 0
    ,is_breaked = 0
    ,attr = []
}).

-endif.

