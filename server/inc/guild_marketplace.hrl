%%%-------------------------------------------------------------------
%%公会宝库
%%% @author linguohui
%%%-------------------------------------------------------------------
-define(guild_marketplace_ver, 1).                           %% 公会宝库版本号
-define(guild_marketplace_market_item_ver, 1).               %% 公会宝库物品信息版本号
-define(guild_marketplace_market_board_ver, 1).              %% 公会宝库公告信息版本号

-define(guild_marketplace_board_type_role, 1).               %% 公会宝库玩家操作
-define(guild_marketplace_board_type_system_market, 2).      %% 公会宝库系统操作
-define(guild_marketplace_board_type_system_secret, 3).      %% 公会宝库公会秘境系统操作
-define(guild_marketplace_board_type_system_war, 4).         %% 公会宝库公会战系统操作
-define(guild_marketplace_board_type_system_monopoly, 5).     %% 公会宝库圣夜奇境系统操作
-define(guild_marketplace_board_operation_put, 1).           %% 公会宝库放入操作
-define(guild_marketplace_board_operation_buy, 2).           %% 公会宝库兑换操作
-define(guild_marketplace_board_operation_end, 3).           %% 公会宝库过期操作

-define(guild_marketplace_sell_time, guild_marketplace_data:get_const(guild_marketplace_sell_time)).%%每个人每天能够售卖的次数
-define(guild_marketplace_board_num, guild_marketplace_data:get_const(guild_marketplace_borad_num)).%%公告保存的条数
-define(open_lev, guild_marketplace_data:get_const(open_lev)).%%宝库开启所需公会等级

-define(push_26904, 26904).
-define(push_26905, 26905).
-define(push_26906, 26906).

%% 物品信息
-record(market_item, {
    %% 版本号
    ver = ?guild_marketplace_market_item_ver              :: pos_integer()
    %% 摊位id
    ,id = 0                                               :: pos_integer()
    %% 物品基础id
    ,base_id = 0                                          :: pos_integer()
    %% 数量
    ,num = 0                                              :: pos_integer()
    %%附加属性 {属性id， 属性值} (属性)
    ,attr = []                                            :: list()
    %%附加属性{附加属性id， 附加属性值}（技能）
    ,extra = []                                           :: list()
    %%神装额外属性{位置， 属性id， 属性值}
    ,holy_eqm_attr = []                                   :: list()
    %%过期时间{数量， 过期时间}
    ,end_time = []                                        :: list()
    %%评分
    ,score = 0                                            :: pos_integer()
}).


%%公告信息
-record(market_board, {
    %%版本号
    ver = ?guild_marketplace_market_board_ver              ::pos_integer()
    %%类型 1玩家 2公会宝库系统 3公会秘境系统
    ,type = ?guild_marketplace_board_type_role             ::pos_integer()
    %%名字
    ,name = <<>>                                           :: bitstring()
    %%操作1放入 2兑换 3过期
    ,operation = ?guild_marketplace_board_operation_put    ::pos_integer()
    %%物品列表 {id, num}
    ,reward_list = []                                      ::list()
    %%操作时间戳
    ,unixtime = 0                                          ::pos_integer()
}).

%% 公会宝库信息
-record(guild_marketplace, {
    %% 版本号
    ver = ?guild_marketplace_ver                       :: pos_integer()
    %%公会id
    ,id = {0, <<>>}                                    ::tuple()
    %%下一个摊位id
    ,next_booth_id = 1                                 :: pos_integer()
    %% 物品信息#market_item{}
    ,item_list = []                                    ::list()
    %% 公告列表#market_board{}
    ,board_list = []                                   ::list()
}).


