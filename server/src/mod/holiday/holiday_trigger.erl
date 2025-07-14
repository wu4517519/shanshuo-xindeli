%%----------------------------------------------------
% 活动触发器 统一入口
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_trigger).
-export([
    fire/2
    ,do_list/3
]).
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("dungeon.hrl").
-include("var.hrl").
-include("personal_push.hrl").

%% @doc 事件触发调用
-spec fire(tuple(), #role{}) -> {ok, #role{}}.
fire(Evt, Role) ->
    case catch do_fire(Evt, Role) of
        ok -> {ok, Role};
        {ok, NRole = #role{}} -> {ok, NRole};
        NRole = #role{} -> {ok, NRole};
        Err1 ->
            ?ERR("角色[~ts]活动触发出错:~w", [Role#role.name, Err1]),
            {ok, Role}
    end.
do_fire(Evt = #evt_pay{}, Role) ->
    List = [
        ?hd_1003_charge_invest, ?hd_91003_charge_invest, ?hd_991003_charge_invest,
        ?hd_1006_charge_sale,  ?hd_91006_charge_sale,  ?hd_991006_charge_sale,
        ?hd_1008_charge_fund, ?hd_91008_charge_fund, ?hd_991008_charge_fund,
        ?hd_1009_charge_back, ?hd_91009_charge_back, ?hd_991009_charge_back,
        ?hd_1012_charge_charge, ?hd_91012_charge_charge, ?hd_991012_charge_charge,
        ?hd_1013_charge_acc, ?hd_91013_charge_acc, ?hd_991013_charge_acc,
        ?hd_1014_charge_sale_star, ?hd_91014_charge_sale_star, ?hd_991014_charge_sale_star,
        ?hd_1015_charge_sale, ?hd_91015_charge_sale, ?hd_991015_charge_sale,
        ?hd_1016_charge_sale, ?hd_91016_charge_sale, ?hd_991016_charge_sale,
        ?hd_1017_charge_sale, ?hd_91017_charge_sale, ?hd_991017_charge_sale,
        ?hd_1018_charge_sale, ?hd_91018_charge_sale, ?hd_991018_charge_sale,
        ?hd_1019_charge_sale, ?hd_91019_charge_sale, ?hd_991019_charge_sale,
        ?hd_1020_charge_sale, ?hd_91020_charge_sale, ?hd_991020_charge_sale,
        ?hd_1026_charge_sale,  ?hd_91026_charge_sale,  ?hd_991026_charge_sale,
        ?hd_3007_func_honor, ?hd_93007_func_honor, ?hd_993007_func_honor,
        ?hd_1021_accumulate_day, ?hd_91021_accumulate_day, ?hd_991021_accumulate_day,
        ?hd_1022_rmb_charge_acc, ?hd_91022_rmb_charge_acc, ?hd_991022_rmb_charge_acc,
        ?hd_1028_rmb_charge_acc, ?hd_91028_rmb_charge_acc, ?hd_991028_rmb_charge_acc,
        ?hd_1029_charge_gift, ?hd_91029_charge_gift, ?hd_991029_charge_gift,
        ?hd_1030_charge_gift, ?hd_91030_charge_gift, ?hd_991030_charge_gift,
        ?hd_1032_charge_skin, ?hd_91032_charge_skin, ?hd_991032_charge_skin,
        ?hd_1033_charge_gift, ?hd_91033_charge_gift, ?hd_991033_charge_gift,
        ?hd_1034_charge_gift, ?hd_91034_charge_gift, ?hd_991034_charge_gift,
        ?hd_1035_charge_sale,  ?hd_91035_charge_sale,  ?hd_991035_charge_sale,
        ?hd_1036_charge_checkin, ?hd_91036_charge_checkin, ?hd_991036_charge_checkin,
        ?hd_1039_mergesrv_sale, ?hd_91039_mergesrv_sale, ?hd_991039_mergesrv_sale, ?hd_9991039_mergesrv_sale,
        ?hd_1041_mergesrv_charge, ?hd_91041_mergesrv_charge, ?hd_991041_mergesrv_charge, ?hd_9991041_mergesrv_charge,
        ?hd_1036_charge_checkin, ?hd_91036_charge_checkin, ?hd_991036_charge_checkin,
        ?hd_1042_charge_gift, ?hd_91042_charge_gift, ?hd_991042_charge_gift,
        ?hd_1043_charge_gift, ?hd_91043_charge_gift, ?hd_991043_charge_gift,
        ?hd_1045_rmb_charge_acc, ?hd_91045_rmb_charge_acc, ?hd_991045_rmb_charge_acc,
        ?hd_1046_rmb_charge_skin_special, ?hd_91046_rmb_charge_skin_special, ?hd_991046_rmb_charge_skin_special,
        ?hd_1048_charge_sale,  ?hd_91048_charge_sale,  ?hd_991048_charge_sale,
        ?hd_1049_charge_gift, ?hd_91049_charge_gift, ?hd_991049_charge_gift,
        ?hd_1051_charge_gift, ?hd_91051_charge_gift, ?hd_991051_charge_gift,
        ?hd_1052_rmb_charge_acc, ?hd_91052_rmb_charge_acc, ?hd_991052_rmb_charge_acc,
        ?hd_1053_new_charge_sale, ?hd_91053_new_charge_sale, ?hd_991053_new_charge_sale,
        ?hd_1054_rmb_charge_acc, ?hd_91054_rmb_charge_acc, ?hd_991054_rmb_charge_acc
    ],
    case charge_misc:charge_sum(Role) >= util:get(holiday_cond_charge_sum, 999999) of
        true ->
            erase(holiday_cond_charge_sum),
            role:redirect(Role, 16601, {});
        _ -> pass
    end,
    {ok, Role1} = holiday_role:reload(Role),
    {ok, NRole} = do_list(List, Role1, Evt),
    NewRole = charge_misc:first_gift(NRole),
    {ok, NewRole};
do_fire(Evt = #evt_pay_acc{}, Role) ->
    List = [
        ?hd_1005_charge_acc, ?hd_91005_charge_acc, ?hd_991005_charge_acc
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_high_recruit{}, Role) ->
    List = [
        ?hd_1037_func_recruit, ?hd_91037_func_recruit, ?hd_991037_func_recruit
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_recruit_high_gift{}, Role) ->
    List = [
        ?hd_1038_func_recruit_high, ?hd_91038_func_recruit_high, ?hd_991038_func_recruit_high
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_convert{}, Role) ->
    List = [
        ?hd_7001_func_coin, ?hd_97001_func_coin, ?hd_997001_func_coin
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_partner_star_up{}, Role) ->
    List = [
        ?hd_3013_func_star_up1, ?hd_93013_func_star_up1, ?hd_993013_func_star_up1,
        ?hd_3014_func_star_up2, ?hd_93014_func_star_up2, ?hd_993014_func_star_up2,
        ?hd_3026_func_star_up_specific, ?hd_93026_func_star_up_specific, ?hd_993026_func_star_up_specific
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_partner_star_up_specific{}, Role) ->
    List = [
        ?hd_3026_func_star_up_specific, ?hd_93026_func_star_up_specific, ?hd_993026_func_star_up_specific
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_dungeon_fast_combat{}, Role) ->
    List = [
        ?hd_7002_rank_fast_combat, ?hd_97002_rank_fast_combat, ?hd_997002_rank_fast_combat
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_shipping{}, Role) ->
    List = [
        ?hd_7003_rank_shipping, ?hd_97003_rank_shipping, ?hd_997003_rank_shipping
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_expedition_fight{}, Role) ->
    List = [
        ?hd_7004_rank_expedition, ?hd_97004_rank_expedition, ?hd_997004_rank_expedition
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_adventure_goto_floor{}, Role) ->
    List = [
        ?hd_7005_rank_adventure, ?hd_97005_rank_adventure, ?hd_997005_rank_adventure
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_adventure_explore{}, Role) ->
    List = [
        ?hd_7005_rank_adventure, ?hd_97005_rank_adventure, ?hd_997005_rank_adventure
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_planes_kill_guard{}, Role) ->
    List = [
        ?hd_7009_rank_secret_dun, ?hd_97009_rank_secret_dun, ?hd_997009_rank_secret_dun
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_holiday_break_egg{}, Role) ->
    List = [
        ?hd_3025_func_break_egg, ?hd_93025_func_break_egg, ?hd_993025_func_break_egg
    ],
    {ok, NewRole} = do_list(List, Role, Evt),
    {ok, NewRole};
do_fire(Evt = #evt_levup{}, Role = #role{lev = Lev}) ->
    List = [
        ?hd_1008_charge_fund, ?hd_91008_charge_fund, ?hd_991008_charge_fund,
        ?hd_1011_charge_login, ?hd_91011_charge_login, ?hd_991011_charge_login,
        ?hd_1024_charge_login,  ?hd_91024_charge_login,  ?hd_991024_charge_login,
        ?hd_1025_charge_login,  ?hd_91025_charge_login,  ?hd_991025_charge_login,
        ?hd_1027_charge_login,  ?hd_91027_charge_login,  ?hd_991027_charge_login,
        ?hd_1040_mergesrv_login,  ?hd_91040_mergesrv_login,  ?hd_991040_mergesrv_login,  ?hd_9991040_mergesrv_login
    ],
    case Lev >= util:get(holiday_cond_lev, 999) of
        true ->
            erase(holiday_cond_lev),
            role:redirect(Role, 16601, {});
        _ -> pass 
    end,
    {ok, NRole} = holiday_role:reload(Role),
    {ok, NRole1} = holiday_personal_fire_gift:fire(NRole, Evt),
    NRole2 = star_gift:fire(NRole1, Evt),
    holiday_lib:push_can_get_rewrd(NRole2),
    do_list(List, NRole2, Evt);
do_fire(Evt = #evt_cli_loaded{}, Role) ->
    List = [
        ?hd_1011_charge_login, ?hd_91011_charge_login, ?hd_991011_charge_login,
        ?hd_3007_func_honor, ?hd_93007_func_honor, ?hd_993007_func_honor,
        ?hd_1024_charge_login,  ?hd_91024_charge_login,  ?hd_991024_charge_login,
        ?hd_1025_charge_login,  ?hd_91025_charge_login,  ?hd_991025_charge_login,
        ?hd_1027_charge_login,  ?hd_91027_charge_login,  ?hd_991027_charge_login,
        ?hd_1040_mergesrv_login,  ?hd_91040_mergesrv_login,  ?hd_991040_mergesrv_login,  ?hd_9991040_mergesrv_login
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_loss_assets{}, Role) ->
    List = [
        ?hd_1007_charge_loss_gold, ?hd_91007_charge_loss_gold, ?hd_991007_charge_loss_gold,
        ?hd_1023_loss_gold, ?hd_91023_loss_gold, ?hd_991023_loss_gold
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_zero_push{}, Role) ->
    List = [
        ?hd_1011_charge_login, ?hd_91011_charge_login, ?hd_991011_charge_login,
        ?hd_3007_func_honor, ?hd_93007_func_honor, ?hd_993007_func_honor,
        ?hd_1024_charge_login,  ?hd_91024_charge_login,  ?hd_991024_charge_login,
        ?hd_1025_charge_login,  ?hd_91025_charge_login,  ?hd_991025_charge_login,
        ?hd_1027_charge_login,  ?hd_91027_charge_login,  ?hd_991027_charge_login,
        ?hd_1040_mergesrv_login,  ?hd_91040_mergesrv_login,  ?hd_991040_mergesrv_login,  ?hd_9991040_mergesrv_login
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_month_card{}, Role) ->
    List = [
        ?hd_3007_func_honor, ?hd_93007_func_honor, ?hd_993007_func_honor
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_gain_activity{}, Role) ->
    List = [
        ?hd_3023_func_login_activity, ?hd_93023_func_login_activity, ?hd_993023_func_login_activity
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_charge_invest{}, Role) ->
    List = [
        ?hd_3007_func_honor, ?hd_93007_func_honor, ?hd_993007_func_honor
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_charge_fund{}, Role) ->
    List = [
        ?hd_3007_func_honor, ?hd_93007_func_honor, ?hd_993007_func_honor
    ],
    do_list(List, Role, Evt);
do_fire(Evt = #evt_partner_star{star = Star}, Role) ->
    List = [
    ],
    NRole = star_gift:fire(Role, Evt),
    NRole1 = gift_trigger:fire(NRole, star, [{?get_partner_star, Star}]),
    do_list(List, NRole1, Evt);
do_fire(Evt = #evt_get_item{}, Role) ->
    List = [
    ],
    Role1 = star_gift:fire(Role, Evt),
    NRole = home:fire(Role1, Evt),
    do_list(List, NRole, Evt);
do_fire(Evt = #evt_star_tower_floor_pass{}, Role) ->
    List = [
    ],
    {ok, NRole} = holiday_personal_fire_gift:fire(Role, Evt),
    do_list(List, NRole, Evt);
do_fire(Evt = #evt_guild_break_skill{}, Role) ->
    List = [
    ],
    {ok, NRole} = holiday_personal_fire_gift:fire(Role, Evt),
    do_list(List, NRole, Evt);
do_fire(_Evt, _Role) ->
    ok.

%% @doc 历遍处理多个活动
do_list([], Role, _Evt) ->
    {ok, Role};
do_list([Bid | T], Role, Evt) ->
    case holiday_lib:get_open_holiday(Bid) of
        Holiday = #holiday{} ->
            case holiday_lib:check_cond(Role, Holiday) of
                false -> do_list(T, Role, Evt);
                true ->
                    case holiday_lib:get_mod(Bid) of
                        undefined -> do_list(T, Role, Evt);
                        Mod ->
                            {ok, NRole} = Mod:fire(Holiday, Role, Evt),
                            do_list(T, NRole, Evt)
                    end
            end;
        _ -> do_list(T, Role, Evt)
    end.
