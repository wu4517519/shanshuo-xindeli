%%----------------------------------------------------
%%  活动变量初始值
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_tv).
-export([
    init_val/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").

%% @doc 初始化值
-spec init_val(pos_integer()) -> any().

%% 投资计划
init_val(?hd_1003_charge_invest) -> {0, []};
init_val(?hd_91003_charge_invest) -> {0, []};
init_val(?hd_991003_charge_invest) -> {0, []};

%% 超值礼包
init_val(?hd_1004_super_gift) -> [];
init_val(?hd_91004_super_gift) -> [];
init_val(?hd_991004_super_gift) -> [];

%% 累充
init_val(?hd_1005_charge_acc) -> {[], []};
init_val(?hd_91005_charge_acc) -> {[], []};
init_val(?hd_991005_charge_acc) -> {[], []};

%% 限时礼包
init_val(?hd_1006_charge_sale) -> [];
init_val(?hd_91006_charge_sale) -> [];
init_val(?hd_991006_charge_sale) -> [];

%% 累计消费
init_val(?hd_1007_charge_loss_gold) -> {[], []};
init_val(?hd_91007_charge_loss_gold) -> {[], []};
init_val(?hd_991007_charge_loss_gold) -> {[], []};

%% 成长基金
init_val(?hd_1008_charge_fund) -> {0, []};
init_val(?hd_91008_charge_fund) -> {0, []};
init_val(?hd_991008_charge_fund) -> {0, []};

%% 充值返利
init_val(?hd_1009_charge_back) -> [];
init_val(?hd_91009_charge_back) -> [];
init_val(?hd_991009_charge_back) -> [];

%% 节日登录
init_val(?hd_1011_charge_login) -> {0, []};
init_val(?hd_91011_charge_login) -> {0, []};
init_val(?hd_991011_charge_login) -> {0, []};

%% 充值返利
init_val(?hd_1012_charge_charge) -> {[], []};
init_val(?hd_91012_charge_charge) -> {[], []};
init_val(?hd_991012_charge_charge) -> {[], []};

%% 累计充值
init_val(?hd_1013_charge_acc) -> {0, []};
init_val(?hd_91013_charge_acc) -> {0, []};
init_val(?hd_991013_charge_acc) -> {0, []};

%% 升星直购
init_val(?hd_1014_charge_sale_star) -> [];
init_val(?hd_91014_charge_sale_star) -> [];
init_val(?hd_991014_charge_sale_star) -> [];

%% 小额直购
init_val(?hd_1015_charge_sale) -> [];
init_val(?hd_91015_charge_sale) -> [];
init_val(?hd_991015_charge_sale) -> [];

init_val(?hd_1016_charge_sale) -> [];
init_val(?hd_91016_charge_sale) -> [];
init_val(?hd_991016_charge_sale) -> [];

init_val(?hd_1017_charge_sale) -> [];
init_val(?hd_91017_charge_sale) -> [];
init_val(?hd_991017_charge_sale) -> [];

init_val(?hd_1018_charge_sale) -> [];
init_val(?hd_91018_charge_sale) -> [];
init_val(?hd_991018_charge_sale) -> [];

init_val(?hd_1019_charge_sale) -> [];
init_val(?hd_91019_charge_sale) -> [];
init_val(?hd_991019_charge_sale) -> [];

init_val(?hd_1020_charge_sale) -> [];
init_val(?hd_91020_charge_sale) -> [];
init_val(?hd_991020_charge_sale) -> [];

init_val(?hd_1021_accumulate_day) -> {0, []};
init_val(?hd_91021_accumulate_day) -> {0, []};
init_val(?hd_991021_accumulate_day) -> {0, []};

%% RMB累计充值
init_val(?hd_1022_rmb_charge_acc) -> {0, []};
init_val(?hd_91022_rmb_charge_acc) -> {0, []};
init_val(?hd_991022_rmb_charge_acc) -> {0, []};

%% 钻石累计消费
init_val(?hd_1023_loss_gold) -> {0, []};
init_val(?hd_91023_loss_gold) -> {0, []};
init_val(?hd_991023_loss_gold) -> {0, []};

%% 节日登录
init_val(?hd_1024_charge_login) -> {0, []};
init_val(?hd_91024_charge_login) -> {0, []};
init_val(?hd_991024_charge_login) -> {0, []};

%% 节日登录
init_val(?hd_1025_charge_login) -> {0, []};
init_val(?hd_91025_charge_login) -> {0, []};
init_val(?hd_991025_charge_login) -> {0, []};

%% 限时礼包2
init_val(?hd_1026_charge_sale) -> [];
init_val(?hd_91026_charge_sale) -> [];
init_val(?hd_991026_charge_sale) -> [];

%% 节日登录
init_val(?hd_1027_charge_login) -> {0, []};
init_val(?hd_91027_charge_login) -> {0, []};
init_val(?hd_991027_charge_login) -> {0, []};

%% RMB累计充值2
init_val(?hd_1028_rmb_charge_acc) -> {0, []};
init_val(?hd_91028_rmb_charge_acc) -> {0, []};
init_val(?hd_991028_rmb_charge_acc) -> {0, []};

%% RMB累计充值2
init_val(?hd_1029_charge_gift) -> [];
init_val(?hd_91029_charge_gift) -> [];
init_val(?hd_991029_charge_gift) -> [];

%% RMB累计充值2
init_val(?hd_1030_charge_gift) -> [];
init_val(?hd_91030_charge_gift) -> [];
init_val(?hd_991030_charge_gift) -> [];

%% RMB累计充值2
init_val(?hd_1033_charge_gift) -> [];
init_val(?hd_91033_charge_gift) -> [];
init_val(?hd_991033_charge_gift) -> [];

%% RMB累计充值2
init_val(?hd_1034_charge_gift) -> [];
init_val(?hd_91034_charge_gift) -> [];
init_val(?hd_991034_charge_gift) -> [];

%% 限时礼包2
init_val(?hd_1035_charge_sale) -> [];
init_val(?hd_91035_charge_sale) -> [];
init_val(?hd_991035_charge_sale) -> [];

%% RMB累计充值2
init_val(?hd_1032_charge_skin) -> 0;
init_val(?hd_91032_charge_skin) -> 0;
init_val(?hd_991032_charge_skin) -> 0;

%% 连充签到
init_val(?hd_1036_charge_checkin) -> {0, 0, 0, 0, []};
init_val(?hd_91036_charge_checkin) -> {0, 0, 0, 0, []};
init_val(?hd_991036_charge_checkin) -> {0, 0, 0, 0, []};

%% 高级召唤
init_val(?hd_1037_func_recruit) -> {0, []};
init_val(?hd_91037_func_recruit) -> {0, []};
init_val(?hd_991037_func_recruit) -> {0, []};

%% 先知召唤豪礼
init_val(?hd_1038_func_recruit_high) -> {0, []};
init_val(?hd_91038_func_recruit_high) -> {0, []};
init_val(?hd_991038_func_recruit_high) -> {0, []};

%% 合服商城
init_val(?hd_1039_mergesrv_sale) -> [];
init_val(?hd_91039_mergesrv_sale) -> [];
init_val(?hd_991039_mergesrv_sale) -> [];
init_val(?hd_9991039_mergesrv_sale) -> [];

%% 合服签到
init_val(?hd_1040_mergesrv_login) -> {0, []};
init_val(?hd_91040_mergesrv_login) -> {0, []};
init_val(?hd_991040_mergesrv_login) -> {0, []};
init_val(?hd_9991040_mergesrv_login) -> {0, []};

%% 合服首充
init_val(?hd_1041_mergesrv_charge) -> {0, []};
init_val(?hd_91041_mergesrv_charge) -> {0, []};
init_val(?hd_991041_mergesrv_charge) -> {0, []};
init_val(?hd_9991041_mergesrv_charge) -> {0, []};

%% 超值特惠礼包
init_val(?hd_1042_charge_gift) -> [];
init_val(?hd_91042_charge_gift) -> [];
init_val(?hd_991042_charge_gift) -> [];

%% RMB累计充值2
init_val(?hd_1043_charge_gift) -> [];
init_val(?hd_91043_charge_gift) -> [];
init_val(?hd_991043_charge_gift) -> [];

%% RMB累计充值3
init_val(?hd_1045_rmb_charge_acc) -> {0, []};
init_val(?hd_91045_rmb_charge_acc) -> {0, []};
init_val(?hd_991045_rmb_charge_acc) -> {0, []};

%% 特殊皮肤直购
init_val(?hd_1046_rmb_charge_skin_special) -> 0;
init_val(?hd_91046_rmb_charge_skin_special) -> 0;
init_val(?hd_991046_rmb_charge_skin_special) -> 0;

%% 限时礼包2
init_val(?hd_1048_charge_sale) -> [];
init_val(?hd_91048_charge_sale) -> [];
init_val(?hd_991048_charge_sale) -> [];

%% 超值特惠礼包
init_val(?hd_1049_charge_gift) -> [];
init_val(?hd_91049_charge_gift) -> [];
init_val(?hd_991049_charge_gift) -> [];

%% RMB累计充值2
init_val(?hd_1051_charge_gift) -> {0, []};
init_val(?hd_91051_charge_gift) -> {0, []};
init_val(?hd_991051_charge_gift) -> {0, []};

%% 新版RMB累计充值
init_val(?hd_1052_rmb_charge_acc) -> {0, []};
init_val(?hd_91052_rmb_charge_acc) -> {0, []};
init_val(?hd_991052_rmb_charge_acc) -> {0, []};

%% 新手礼包直购商城
init_val(?hd_1053_new_charge_sale) -> [];
init_val(?hd_91053_new_charge_sale) -> [];
init_val(?hd_991053_new_charge_sale) -> [];

%% 增加50元档的新版RMB累计充值
init_val(?hd_1054_rmb_charge_acc) -> {0, []};
init_val(?hd_91054_rmb_charge_acc) -> {0, []};
init_val(?hd_991054_rmb_charge_acc) -> {0, []};

%% 活动BOSS
init_val(?hd_3001_func_boss) -> 0;
init_val(?hd_93001_func_boss) -> 0;
init_val(?hd_993001_func_boss) -> 0;

%% 限时兑换
init_val(?hd_3003_func_drop) -> [];
init_val(?hd_93003_func_drop) -> [];
init_val(?hd_993003_func_drop) -> [];

init_val(?hd_3010_func_drop) -> [];
init_val(?hd_93010_func_drop) -> [];
init_val(?hd_993010_func_drop) -> [];

init_val(?hd_3011_func_drop) -> [];
init_val(?hd_93011_func_drop) -> [];
init_val(?hd_993011_func_drop) -> [];

init_val(?hd_3012_func_drop) -> [];
init_val(?hd_93012_func_drop) -> [];
init_val(?hd_993012_func_drop) -> [];

init_val(?hd_3017_func_drop) -> [];
init_val(?hd_93017_func_drop) -> [];
init_val(?hd_993017_func_drop) -> [];

init_val(?hd_3013_func_star_up1) -> [];
init_val(?hd_93013_func_star_up1) -> [];
init_val(?hd_993013_func_star_up1) -> [];

init_val(?hd_3014_func_star_up2) -> [];
init_val(?hd_93014_func_star_up2) -> [];
init_val(?hd_993014_func_star_up2) -> [];

init_val(?hd_3026_func_star_up_specific) -> [];
init_val(?hd_93026_func_star_up_specific) -> [];
init_val(?hd_993026_func_star_up_specific) -> [];

%% 十星置换
init_val(?hd_3027_func_partner_convert) -> [];
init_val(?hd_93027_func_partner_convert) -> [];
init_val(?hd_993027_func_partner_convert) -> [];

%% 团购
init_val(?hd_3009_func_groupon) -> {0, []};
init_val(?hd_93009_func_groupon) -> {0, []};
init_val(?hd_993009_func_groupon) -> {0, []};

%% 欢乐元宵 {等级，经验，展示数据，已领取等级奖励，制作次数限制}
init_val(?hd_3016_func_make) -> {1, 0, [], [], []};
init_val(?hd_93016_func_make) -> {1, 0, [], [], []};
init_val(?hd_993016_func_make) -> {1, 0, [], [], []};

%% 元宵冒险
init_val(?hd_3018_func_lantern_adventure) -> [];
init_val(?hd_93018_func_lantern_adventure) -> [];
init_val(?hd_993018_func_lantern_adventure) -> [];

%% 元宵冒险1
init_val(?hd_3031_func_lantern_adventure) -> [];
init_val(?hd_93031_func_lantern_adventure) -> [];
init_val(?hd_993031_func_lantern_adventure) -> [];

%% 元宵冒险2
init_val(?hd_3032_func_lantern_adventure) -> [];
init_val(?hd_93032_func_lantern_adventure) -> [];
init_val(?hd_993032_func_lantern_adventure) -> [];

%% 元宵冒险3
init_val(?hd_3033_func_lantern_adventure) -> [];
init_val(?hd_93033_func_lantern_adventure) -> [];
init_val(?hd_993033_func_lantern_adventure) -> [];
init_val(?hd_9993033_func_lantern_adventure) -> [];

%% 满减活动
init_val(?hd_3021_func_full_reduction) -> [];
init_val(?hd_93021_func_full_reduction) -> [];
init_val(?hd_993021_func_full_reduction) -> [];

%% 登陆活跃度活动
init_val(?hd_3023_func_login_activity) -> {0, []};
init_val(?hd_93023_func_login_activity) -> {0, []};
init_val(?hd_993023_func_login_activity) -> {0, []};

%% 登陆活跃度活动
init_val(?hd_3025_func_break_egg) -> {0, []};
init_val(?hd_93025_func_break_egg) -> {0, []};
init_val(?hd_993025_func_break_egg) -> {0, []};

%% 登陆活跃度活动
init_val(?hd_3028_exchange) -> {[], []};
init_val(?hd_93028_exchange) -> {[], []};
init_val(?hd_993028_exchange) -> {[], []};

init_val(?hd_3029_snatch) -> [];
init_val(?hd_93029_snatch) -> [];
init_val(?hd_993029_snatch) -> [];

init_val(?hd_3040_monopoly) -> [];
init_val(?hd_93040_monopoly) -> [];
init_val(?hd_993040_monopoly) -> [];

init_val(?hd_3043_func_carnival) -> {0, 0, []};
init_val(?hd_93043_func_carnival) -> {0, 0, []};
init_val(?hd_993043_func_carnival) -> {0, 0, []};

init_val(?hd_3044_func_sprite_decompound) -> 0;
init_val(?hd_93044_func_sprite_decompound) -> 0;
init_val(?hd_993044_func_sprite_decompound) -> 0;

init_val(?hd_3048_func_h5_year) -> {0, <<>>};
init_val(?hd_93048_func_h5_year) -> {0, <<>>};
init_val(?hd_993048_func_h5_year) -> {0, <<>>};

%% 活动BOSS
init_val(?hd_7001_func_coin) -> {0, []};
init_val(?hd_97001_func_coin) -> {0, []};
init_val(?hd_997001_func_coin) -> {0, []};

init_val(?hd_7002_rank_fast_combat) -> {0, []};
init_val(?hd_97002_rank_fast_combat) -> {0, []};
init_val(?hd_997002_rank_fast_combat) -> {0, []};

init_val(?hd_7003_rank_shipping) -> {0, []};
init_val(?hd_97003_rank_shipping) -> {0, []};
init_val(?hd_997003_rank_shipping) -> {0, []};

init_val(?hd_7004_rank_expedition) -> {0, 0, []};
init_val(?hd_97004_rank_expedition) -> {0, 0, []};
init_val(?hd_997004_rank_expedition) -> {0, 0, []};

init_val(?hd_7005_rank_adventure) -> {0, 0, 0, []};
init_val(?hd_97005_rank_adventure) -> {0, 0, 0, []};
init_val(?hd_997005_rank_adventure) -> {0, 0, 0, []};

init_val(?hd_7009_rank_secret_dun) -> {0, []};
init_val(?hd_97009_rank_secret_dun) -> {0, []};
init_val(?hd_997009_rank_secret_dun) -> {0, []};

%% 神将活动
init_val(?hd_3006_func_partner) -> [];
init_val(?hd_93006_func_partner) -> [];
init_val(?hd_993006_func_partner) -> [];

%% 闪烁之光称号礼活动
init_val(?hd_3007_func_honor) -> {0, []};
init_val(?hd_93007_func_honor) -> {0, []};
init_val(?hd_993007_func_honor) -> {0, []};

%% 开工福利
init_val(?hd_3020_func_work_start) -> [];
init_val(?hd_93020_func_work_start) -> [];

%% 不放回皮肤抽奖(当前抽奖次数，奖励池{池库id, 物品id, 数量num, 概率weight, n次必不出，n次必出})
init_val(?hd_3036_func_skin_draw) -> {1, []};
init_val(?hd_93036_func_skin_draw) -> {1, []};
init_val(?hd_993036_func_skin_draw) -> {1, []};

%% 活动预告
init_val(?hd_3038_advance) -> [];
init_val(?hd_93038_advance) -> [];
init_val(?hd_993038_advance) -> [];

%% 火花活动商城
init_val(?hd_3037_func_petard) -> [];
init_val(?hd_93037_func_petard) -> [];
init_val(?hd_993037_func_petard) -> [];

%% 情人节活动商城
init_val(?hd_3049_func_valentines) -> [];
init_val(?hd_93049_func_valentines) -> [];
init_val(?hd_993049_func_valentines) -> [];

init_val(_Bid) ->
    ?ERR("init_val::Bid=~w", [_Bid]),
    undefined.
