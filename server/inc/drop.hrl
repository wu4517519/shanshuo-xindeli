%%----------------------------------------------------
%% 掉落结构定义
%% 
%% @author whjing2012
%%----------------------------------------------------

-define(DROP_BAG_VER                , 1).           %% 掉落背包版本号
-define(DROP_LIMIT_VER              , 1).           %% 掉落数据版本号

-define(drop_allot_1_duzi           ,1).            %% 如果是1:各人独自掉落，则每个人各自进入掉落物品个数计算，然后进入随机物品计算
-define(drop_allot_2_suiji          ,2).            %% 如果是2:随机一队员，则先进入进入掉落物品个数计算，再进入物品分配流程
-define(drop_allot_3_duiyuan        ,3).            %% 如果是3:全队复制，则先进入掉落物品个数计算，再进入随机物品计算
-define(drop_allot_4_duizhang       ,4).            %% 如果是4:只掉队长，则只有队长直接进入掉落物品个数计算，然后进入随机物品计算

-define(drop_limit_flag_mon       ,1).            %% 取怪物的
-define(drop_limit_flag_mon_cache ,2).            %% 取缓存的
-define(drop_limit_flag_common    ,3).            %% 通用调用

%% 掉落限制数据
-record(drop_limit, {
    ver                             = ?DROP_LIMIT_VER
    , time_val                      = []            %% 临时变量
    , count_val                     = []            %% 次数的临时变量
    , down_val                      = []            %% 下限;多少次不出
    , up_val                        = []            %% 上限;多少次必出
}).

%% 角色掉落背包;用于限制掉落
-record(drop_bag, {
      ver                           = ?DROP_BAG_VER
    , id                            = {0, <<>>}
    , mon                           = #drop_limit{}%% 怪物掉落数据；野外+副本
    , mon_cache                     = #drop_limit{}%% 怪物掉落缓存数据；野外+副本；用于副本回滚
    , common                        = #drop_limit{}%% 常规掉落
}).

-record(drop_total, {
    %% 掉落ID
    drop_id             = 0
    %% 名称
    , name              = <<>>
    %% 分配规则
    , allot             = 0
    %% 权品概率
    , super_r           = 0
    %% 一次掉落概率
    , first_r           = 0
    %% 二次掉落概率
    , second_r          = 0
    %% 三次掉落概率
    , third_r           = 0
    %% 公告
    , notice_msg        = <<>>
}).

-record(drop_son, {
     drop_id            = 0
    , name              = <<>>
    , item_bid          = 0
    , item_name         = <<>>
    , item_num          = 0
    , bind              = 1
    , rand              = 0
    , is_notice         = 0
    , career            = 0
    , lev               = 0
    , self_time         = 0         %% 个人时间限制   {100, 2} 个人100秒内出现2次
    , srv_time          = 0         %% 服务器时间限制 {100, 2} 服务器100秒出现2
    , self_count        = 0         %% 个人次数限制   {100, 2} 个人100次内出现2次
    , srv_count         = 0         %% 服务器次数限制 {100, 2} 服务器100次内出现2次
    , self_down         = 0         %% 个人下限保底   {type,次数n}
    , self_up           = 0         %% 个人上限保底   {type,次数n}
    , world_lev         = 0         %% 世界等级限制
}).

-record(drop_group, {
      group             = 0
    , item_bid          = 0
    , item_name         = <<>>
    , item_num          = 0
    , bind              = 1
    , rand              = 0
    , career            = 0
    , lev               = 0
}).


-record(drop_role, {
      id                = {0, <<>>}
    , career            = 0         %% 职业
    , lev               = 0         %% 等级
    , name              = <<>>
    , num_best          = 0         %% 极品数量
    , num_common        = 0         %% 普通数量
    , is_person_limit   = 1         %% 是否走个人限制;默认是走的

    , drop_total        = undefined
    , limit_flag        = ?drop_limit_flag_mon
    , drop_limit        = #drop_limit{}
    , common_list       = []         %% 获取到的普通列表
    , best_list         = []         %% 获取到的极品列表
    , item_list         = []         %% 获取到的物品
    , notice_list       = []         %% 需要公告的掉落物品列表
}).
