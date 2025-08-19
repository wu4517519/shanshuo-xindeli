%%----------------------------------------------------
%  神装
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_HOLY_EQM_SET_VER, 1).     %% 版本号
-define(HOLY_EQM_SET_CELL, 1).      %% 结构版本

-define(holy_eqm_free_cell, 3).    %% 初始神装管理格子

%% 神装随机库
-record(holy_eqm_attr_data, {
    group_id = 0
    ,attr
    ,time_min = 0
    ,time_max = 0
    ,val_range = []
    ,first_pro = 0
    ,reset_pro = 0
}).

%% 神装管理
-record(m_holy_eqm_set, {
    ver = ?M_HOLY_EQM_SET_VER
    ,num = 0          %% 开启的神装管理格子数量
    ,buy_num = 0      %% 购买格子的次数
    ,next_id = 1      %% 下一个ID
    ,list = []        %% 管理列表
}).

%% 神装管理结构
-record(holy_eqm_set_cell, {
    ver = ?HOLY_EQM_SET_CELL
    ,id = 0
    ,partner_id = 0  %% 装配的伙伴ID
    ,name = <<>>
    ,list = []       %% 对应关系{partnerId, item_id}
}).