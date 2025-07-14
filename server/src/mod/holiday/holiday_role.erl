%%----------------------------------------------------
% 个人活动类型处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_role).
-export([
    login/1
    ,repair_hd_3028/1
    ,reload/1
    ,zero_flush/1
    ,parse_time/2
    ,parse_son_time/2
    ,reg_day/2
    ,repair_hd/0
    ,repair_hd_7004/1
]).
-include("activity.hrl").
-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("holiday.hrl").
-include("condition.hrl").
-include("var.hrl").
-include("assets.hrl").
-include("break_egg.hrl").
-include("log.hrl").
-include("expedition.hrl").

-define(holiday_reload_lists, [
    {holiday_boss, login, []}
    ,{holiday_lanterm_adventure, login, []}
    ,{holiday_lanterm_adventure1, login, []}
    ,{holiday_lanterm_adventure2, login, []}
    ,{holiday_lanterm_adventure3, login, []}
    ,{holiday_skin_draw, zero_flush, []}
    ,{holiday_term_begins, login, []}
    ,{holiday_petard, login, []}
    ,{monopoly_maps, login, []}
%%    ,{secret_dun, zero_flush, []}
    ,{holiday_optional_lottery, zero_flush, []}
    ,{holiday_nian, zero_flush, []}
    ,{holiday_lucky_dog_lib, zero_flush, []}
    ,{holiday_valentines, zero_flush, []}
    ,{partner, calc_hd_3030_var, []}
    ,{holiday_valentine_boss, zero_flush, []}
    ,{holiday_new_week_card, zero_flush, []}
    ,{holiday_practise_tower_lib, zero_flush, []}
]).

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role) ->
    {ok, Role1} = reload(Role),
    repair([?hd_1005_charge_acc, ?hd_1011_charge_login, ?hd_1021_accumulate_day, ?hd_1024_charge_login, ?hd_1025_charge_login, ?hd_3023_func_login_activity, ?hd_3030_partner_rebirth, ?hd_7004_rank_expedition, ?hd_1022_rmb_charge_acc], Role1).
repair([], Role) ->
    {ok, Role};
repair([I | T], Role) ->
    {ok, NRole} = do_repair(I, Role),
    repair(T, NRole).
do_repair(?hd_1005_charge_acc, Role) ->
    case var:get_var(Role, day, ?var_day_hd_1005_charge_acc, 0) of
        N when is_integer(N) andalso N > 0 -> 
            case holiday_lib:get_open_holiday(91005) of
                #holiday{camp_id = CampId} ->
                    {ok, var:set_var(Role, day, ?var_day_hd_1005_charge_acc, [{CampId,N}])};
                _ ->
                    {ok, var:set_var(Role, day, ?var_day_hd_1005_charge_acc, [{0,N}])} 
            end;
        _ -> {ok, Role}
    end;
do_repair(?hd_1011_charge_login, Role) ->
    case var:get_var(Role, day, ?var_day_partner_login, 0) of
        N when is_integer(N) andalso N > 0 -> 
            case holiday_lib:get_open_holiday(91011) of
                #holiday{camp_id = CampId} ->
                    {ok, var:set_var(Role, day, ?var_day_partner_login, [{CampId,N}])};
                _ ->
                    {ok, var:set_var(Role, day, ?var_day_partner_login, [{0,N}])} 
            end;
        _ -> {ok, Role}
    end;
do_repair(?hd_1024_charge_login, Role) ->
    case var:get_var(Role, day, ?var_day_partner_login_2, 0) of
        N when is_integer(N) andalso N > 0 ->
            case holiday_lib:get_open_holiday(91024) of
                #holiday{camp_id = CampId} ->
                    {ok, var:set_var(Role, day, ?var_day_partner_login_2, [{CampId,N}])};
                _ ->
                    {ok, var:set_var(Role, day, ?var_day_partner_login_2, [{0,N}])}
            end;
        _ -> {ok, Role}
    end;
do_repair(?hd_1025_charge_login, Role) ->
    case var:get_var(Role, day, ?var_day_partner_login_3, 0) of
        N when is_integer(N) andalso N > 0 ->
            case holiday_lib:get_open_holiday(91025) of
                #holiday{camp_id = CampId} ->
                    {ok, var:set_var(Role, day, ?var_day_partner_login_3, [{CampId,N}])};
                _ ->
                    {ok, var:set_var(Role, day, ?var_day_partner_login_3, [{0,N}])}
            end;
        _ -> {ok, Role}
    end;
do_repair(?hd_1021_accumulate_day, Role) ->
    case var:get_var(Role, day, ?var_day_hd_1021_accumulate_day, 0) of
        N when is_integer(N) andalso N > 0 ->
            case holiday_lib:get_open_holiday(991021) of
                #holiday{camp_id = CampId} ->
                    {ok, var:set_var(Role, day, ?var_day_hd_1021_accumulate_day, [{CampId,{0, N}}])};
                _ ->
                    {ok, var:set_var(Role, day, ?var_day_hd_1021_accumulate_day, [{0,{0, N}}])}
            end;
        _ -> {ok, Role}
    end;
do_repair(?hd_3023_func_login_activity, Role = #role{assets = #assets{activity = Activity}, m_var = #m_var{last_reset_time = LastResetTime}}) -> %% 开活动当天补充进度
    case holiday_lib:get_open_holiday(Role, [?hd_3023_func_login_activity, ?hd_93023_func_login_activity, ?hd_993023_func_login_activity])  of
        Holiday = #holiday{camp_id = CampId, bid = Bid} ->
            case date:is_same_day(LastResetTime, date:unixtime()) of
                true ->  %% 今天发生过重置才补充进度，否则不补
                    {Count, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
                    case Activity > Count of
                        true ->
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, Role, {Activity, GetAimList}, ExpireSec),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
do_repair(?hd_3030_partner_rebirth, Role) -> %% 给补发
    case holiday_lib:get_open_holiday(Role, [?hd_3030_partner_rebirth, ?hd_93030_partner_rebirth, ?hd_993030_partner_rebirth])  of
        #holiday{} ->
%%            IsMail = var:get_var(Role, other, ?var_other_is_rebirth_phoenix, 0),
            IsMail = var:get_var(Role, other, ?var_other_is_rebirth_phoenix_pan, 0),
            case IsMail == 1 of
                true -> %% 已经发送过了
                    {ok, Role};
                _ ->
                    MailItem = [{10010, 10}],  %% 10个魂石
                    {Assets, Items} = format:split_assets_items(MailItem),
%%                    {ok, NRole} = mail:add(Role, {?T("系统邮件"), ?T("亲爱的冒险者大人：\n        由于您在2月13日维护之前将<div fontcolor=#c23f35>「潘」</div>提升了至10星及以上，附件是小助手赠与您的【重生材料】，您可以前往<div fontcolor=#c23f35>【限时活动-限时重生】</div>页面进行使用，材料<div fontcolor=#c23f35>仅可用于「潘」回退操作</div>，详情请前往活动页面查看\n【注意】可进行回退操作的时间段为：<div fontcolor=#c23f35>2月13日维护后至2月19日23:59</div>。过期后道具将回收，并无法进行回退操作"), Assets, Items, ?LS("运营活动_潘重生"), ?day_s(3) + date:unixtime()}),
                    {ok, NRole} = mail:add(Role, {?T("系统邮件"), ?T("亲爱的冒险者大人：\n        附件是小助手赠与您的【重生材料】，在2月13日维护之前将<div fontcolor=#c23f35>「潘」</div>提升了至10星及以上的玩家，可以前往<div fontcolor=#c23f35>【限时活动-限时重生】</div>页面进行使用，材料<div fontcolor=#c23f35>仅可用于「潘」回退操作</div>，详情请前往活动页面查看\n【注意】可进行回退操作的时间段为：<div fontcolor=#c23f35>2月13日维护后至2月19日23:59</div>。过期后道具将被销毁，并无法进行回退操作"), Assets, Items, ?LS("运营活动_潘重生"), ?day_s(3) + date:unixtime()}),
%%                    NewRole = var:set_var(NRole, other, ?var_other_is_rebirth_phoenix, 1),
                    NewRole = var:set_var(NRole, other, ?var_other_is_rebirth_phoenix_pan, 1),
                    {ok, NewRole}
            end;
        _ ->
            {ok, Role}
    end;
%% 第一天漏开远征排行，所以补进度 2019/10/14
do_repair(?hd_7004_rank_expedition, Role = #role{id = {_, SrvId}, m_expedition = #m_expedition{last_join_time = LastJoinTime, difficulty = Difficulty, guard_id = GuardId}}) -> %% 补排行次数
    case lists:member(SrvId, [<<"symlf_1">>, <<"symlf_2">>, <<"local_1">>, <<"release2_1">>, <<"release2_2">>]) of
        true ->  %% 只有一二服有影响
            case holiday_lib:get_open_holiday(Role, [?hd_7004_rank_expedition, ?hd_97004_rank_expedition, ?hd_997004_rank_expedition])  of
                Holiday = #holiday{camp_id = CampId, bid = Bid, reward = [Reward, _]} ->
                    Now = date:unixtime(),
                    case LastJoinTime >= 1570982400 andalso Now < 1571155200 of %% 在10/14~10/16之间才处理
                        true ->
                            {Count, RankCount, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
                            AddCount = if  %% 根据难度增加分数
                                           Difficulty =:= 2-> 2;
                                           Difficulty =:= 3 -> 3;
                                           true -> 1
                                       end,
                            NewCount = expedition:pass_floor(GuardId - 1),
                            NewRankCount = NewCount * AddCount,
                            case NewCount > Count of
                                true ->  %% 漏的次数真的大于才做处理，否则就是正常的

                                    Fun =
                                        fun({Aim, NeedCount, _Award, _BStr}, Acc) ->
                                            case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
                                                ?holiday_status_not when NeedCount =< NewCount ->
                                                    [{Aim, ?holiday_status_act} | Acc];
                                                Status ->
                                                    [{Aim, Status} | Acc]
                                            end
                                        end,
                                    NewList = lists:foldl(Fun, [], Reward),
                                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                    NewRole = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewRankCount, NewList}, ExpireSec),
                                    ?INFO("~w的~ts角色做了排行榜补发处理, 旧数据:~w 新数据:~w", [Role#role.id, Role#role.name, {Count, RankCount, Lists}, {NewCount, NewRankCount, NewList}]),
                                    rank_listener:handle(expedition, NewRole, #{time => Now, count => NewRankCount}),
                                    {ok, NewRole};
                                _ ->
                                    {ok, Role}
                            end;
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
do_repair(?hd_1022_rmb_charge_acc, Role = #role{id = RoleId = {_, SrvId}}) -> %% 给补发
    case lists:member(SrvId, [<<"symlf_1">>, <<"symlf_2">>, <<"local_1">>, <<"release2_1">>, <<"release2_2">>]) of
        true ->  %% 只有一二服有影响
            case holiday_lib:get_open_holiday(Role, [?hd_1022_rmb_charge_acc, ?hd_91022_rmb_charge_acc, ?hd_991022_rmb_charge_acc])  of
                Holiday = #holiday{camp_id = CampId = 46064, bid = Bid, reward = Reward} -> %% 只有这个的才需要处理46064
                    Now = date:unixtime(),
                    case Now < 1571068800 of %% 在10/14~10/15之间才处理
                        true ->
                            NewMoney = charge_lib:calc_charge(RoleId, 1570982400, Now),
                            {OldMoney, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
                            case NewMoney > OldMoney of
                                true ->  %% 漏的次数真的大于才做处理，否则就是正常的
                                    Fun =
                                        fun(I, L) ->
                                            Aim = element(1, I),
                                            case lists:keyfind(Aim, 1, GetAimList) of
                                                false when NewMoney >= Aim -> [{Aim, ?holiday_status_act} | L];
                                                false -> L;
                                                Temp -> [Temp|L]
                                            end
                                        end,
                                    NewGetAimList = lists:foldl(Fun, [], Reward),
                                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                    NewRole = holiday_lib:set_tv_val(CampId, Role, {NewMoney, NewGetAimList}, ExpireSec),
                                    ?INFO("~w的~ts角色做了累充补发处理, 旧数据:~w 新数据:~w", [Role#role.id, Role#role.name, {OldMoney, GetAimList}, {NewMoney, NewGetAimList}]),
                                    {ok, NewRole};
                                _ ->
                                    {ok, Role}
                            end;
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% 修复2019/5/17只对0点在线玩家刷新的BUG
repair_hd_3028(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3028_exchange, ?hd_93028_exchange, ?hd_993028_exchange])  of
        Holiday = #holiday{camp_id = CampId, bid = Bid} ->
            IsRepair = var:get_var(Role, other, ?var_other_is_repair_hd_3028, 0),
            case IsRepair == 1 of
                true -> %% 已经修复啦
                    {ok, Role};
                _ ->
                    {_DayList, BuyList} = holiday_lib:get_tv_val(CampId, Bid, Role),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole0 = holiday_lib:set_tv_val(CampId, Role, {[], BuyList}, ExpireSec),
                    NewRole = var:set_var(NewRole0, other, ?var_other_is_repair_hd_3028, 1),
                    {ok, NewRole}
            end;
        _ ->
            NewRole = var:set_var(Role, other, ?var_other_is_repair_hd_3028, 1),
            {ok, NewRole}
    end.

%% 2019/10/14修复活动晚开
repair_hd() ->
    role_group:apply(world, {?MODULE, repair_hd_7004, []}).
repair_hd_7004(Role) ->
    repair([?hd_7004_rank_expedition, ?hd_1022_rmb_charge_acc], Role).

%% @doc 0点更新处理
-spec zero_flush(#role{}) -> ok | {ok, #role{}}.
zero_flush(all) ->
    role_group:apply(world, {?MODULE, zero_flush, []});
zero_flush(Role) ->
    BidL = [
        ?hd_1003_charge_invest, ?hd_91003_charge_invest, ?hd_991003_charge_invest,
        ?hd_1005_charge_acc, ?hd_91005_charge_acc, ?hd_991005_charge_acc,
        ?hd_1006_charge_sale,  ?hd_91006_charge_sale,  ?hd_991006_charge_sale,
        ?hd_1011_charge_login,  ?hd_91011_charge_login,  ?hd_991011_charge_login,
        ?hd_3007_func_honor,  ?hd_93007_func_honor,  ?hd_993007_func_honor,
%%        ?hd_1021_accumulate_day,  ?hd_91021_accumulate_day,  ?hd_991021_accumulate_day,
        ?hd_1022_rmb_charge_acc, ?hd_91022_rmb_charge_acc, ?hd_991022_rmb_charge_acc,
        ?hd_1024_charge_login,  ?hd_91024_charge_login,  ?hd_991024_charge_login,
        ?hd_1025_charge_login,  ?hd_91025_charge_login,  ?hd_991025_charge_login,
        ?hd_1026_charge_sale,  ?hd_91026_charge_sale,  ?hd_991026_charge_sale,
        ?hd_1027_charge_login,  ?hd_91027_charge_login,  ?hd_991027_charge_login,
        ?hd_1028_rmb_charge_acc, ?hd_91028_rmb_charge_acc, ?hd_991028_rmb_charge_acc,
        ?hd_1035_charge_sale,  ?hd_91035_charge_sale,  ?hd_991035_charge_sale,
        ?hd_3009_func_groupon, ?hd_93009_func_groupon, ?hd_993009_func_groupon,
        ?hd_3013_func_star_up1, ?hd_93013_func_star_up1, ?hd_993013_func_star_up1,
        ?hd_3014_func_star_up2, ?hd_93014_func_star_up2, ?hd_993014_func_star_up2,
        ?hd_3021_func_full_reduction, ?hd_93021_func_full_reduction, ?hd_993021_func_full_reduction,
        ?hd_3026_func_star_up_specific, ?hd_93026_func_star_up_specific, ?hd_993026_func_star_up_specific,
        ?hd_3028_exchange, ?hd_93028_exchange, ?hd_993028_exchange,
        ?hd_1036_charge_checkin, ?hd_91036_charge_checkin, ?hd_991036_charge_checkin,
        ?hd_1037_func_recruit, ?hd_91037_func_recruit, ?hd_991037_func_recruit,
        ?hd_1038_func_recruit_high, ?hd_91038_func_recruit_high, ?hd_991038_func_recruit_high,
        ?hd_1039_mergesrv_sale, ?hd_91039_mergesrv_sale, ?hd_991039_mergesrv_sale, ?hd_9991039_mergesrv_sale,
        ?hd_1040_mergesrv_login, ?hd_91040_mergesrv_login, ?hd_991040_mergesrv_login, ?hd_9991040_mergesrv_login,
        ?hd_1041_mergesrv_charge, ?hd_91041_mergesrv_charge, ?hd_991041_mergesrv_charge, ?hd_9991041_mergesrv_charge,
        ?hd_1045_rmb_charge_acc, ?hd_91045_rmb_charge_acc, ?hd_991045_rmb_charge_acc,
        ?hd_7009_rank_secret_dun, ?hd_97009_rank_secret_dun, ?hd_997009_rank_secret_dun,
        ?hd_3044_func_sprite_decompound, ?hd_93044_func_sprite_decompound, ?hd_993044_func_sprite_decompound,
        ?hd_1048_charge_sale,  ?hd_91048_charge_sale,  ?hd_991048_charge_sale,
        ?hd_1052_rmb_charge_acc, ?hd_91052_rmb_charge_acc, ?hd_991052_rmb_charge_acc,
        ?hd_1053_new_charge_sale, ?hd_91053_new_charge_sale, ?hd_991053_new_charge_sale,
        ?hd_1054_rmb_charge_acc, ?hd_91054_rmb_charge_acc, ?hd_991054_rmb_charge_acc
    ],
    CampIdL = holiday_lib:get_tv_camp_id(Role),
    List1 = zero_flush_holiday(CampIdL, BidL, Role, []),
    BidL2 = [
        ?hd_3030_partner_rebirth, ?hd_93030_partner_rebirth, ?hd_993030_partner_rebirth
    ],
    AllL = holiday_lib:get_holiday_list(BidL2, List1),
    FlushRole = zero_flush(Role, AllL),
    NRole = close_son_data(FlushRole, AllL),
    reload(NRole).

zero_flush(Role, []) -> Role;
zero_flush(Role, [Holiday = #holiday{bid = Bid} | Rest]) ->
    NewRole =
        case holiday_lib:get_mod(Bid) of
            undefined ->
                Role;
            Mod ->
                case catch Mod:zero_flush(Role, Holiday) of
                    NRole = #role{} ->
                        NRole;
                    Err ->
                        ?ERR("[~ts]活动0点更新[Bid:~w][Mod:~w]错误:~w", [Role#role.name, Bid, Mod, Err]),
                        Role
                end
        end,
    zero_flush(NewRole, Rest).

%% @doc 重载角色活动
-spec reload(#role{}) -> {ok, #role{}}.
reload(all) ->
    role_group:apply(world, {?MODULE, reload, []});
reload(Role = #role{platform = <<"verifyios">>}) ->
    put(?holiday_role_cache, []),
    put(?holiday_role_son_cache, #{}),
    {ok, Role};
reload(Role) ->
    put(?holiday_role_cache, []),
    put(?holiday_role_son_cache, #{}),
    holiday_ico:reset_flush(),
    Now = date:unixtime(),
    SrvId = sys_lib:srv_id(),
    NRole = load_data_total(holiday_role_data:list_total(), Role, SrvId, Now),
    SonStatusL = [
        [?hd_1008_charge_fund, ?hd_91008_charge_fund, ?hd_991008_charge_fund],
        [?hd_1014_charge_sale_star, ?hd_991014_charge_sale_star],
        [?hd_91014_charge_sale_star],
        [?hd_1015_charge_sale, ?hd_91015_charge_sale, ?hd_991015_charge_sale],
        [?hd_1016_charge_sale, ?hd_91016_charge_sale, ?hd_991016_charge_sale],
        [?hd_1017_charge_sale, ?hd_91017_charge_sale, ?hd_991017_charge_sale],
        [?hd_1018_charge_sale, ?hd_91018_charge_sale, ?hd_991018_charge_sale],
        [?hd_1019_charge_sale, ?hd_91019_charge_sale, ?hd_991019_charge_sale],
        [?hd_1020_charge_sale, ?hd_91020_charge_sale, ?hd_991020_charge_sale],
        [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg],
        [?hd_7007_func_boss_new, ?hd_97007_func_boss_new, ?hd_997007_func_boss_new]
    ],
    NewRoleT = check_status(NRole, SonStatusL),
    {ok, NewRoleT_1} = lev_gift:login(NewRoleT),
    {ok, NewRole} = holiday_snatch_lib:login(NewRoleT_1),
    check_ico_status(Role, [
        ?activity_holiday_role
        ,{?activity_holiday_login, [?hd_991011_charge_login]}
        ,{?activity_holiday_spring_login, [?hd_991024_charge_login]}
        ,{?activity_holiday_Valentine_login, [?hd_991025_charge_login]}
        ,{?activity_1029_charge_gift, [?hd_91029_charge_gift]}
    ]),
    %% 活动类型的0点重置数据放在这里，在var中调用会有玩家先判断活动未开启 后活动0点更新活动重新开启的情况
    NewRole2 = reload_list(?holiday_reload_lists, NewRole),
    {ok, NewRole2}.

%% @doc 0点更新处理
reload_list([], Role) ->
    Role;
reload_list([{Mod, Fun, Args0} | T], Role = #role{name = Name}) ->
    ArgFun =
        fun(A) -> A
        end,
    Args = [ArgFun(A) || A <- Args0],
    NewArgs = case {Mod, Fun} of
                  _ -> [Role | Args]
              end,
    case catch erlang:apply(Mod, Fun, NewArgs) of
        ok ->
            reload_list(T, Role);
        {ok, NRole} when is_record(NRole, role) ->
            reload_list(T, NRole);
        NRole = #role{} ->
            reload_list(T, NRole);
        _Err ->
            ?ERR("角色[~ts]执行活动0点刷新调用[~w:~w:~w]时发生异常：~w", [Name, Mod, Fun, Args, _Err]),
            reload_list(T, Role)
    end;
reload_list([_ | T], Role) ->
    reload_list(T, Role).

%% @doc 检查活动状态
check_status(Role, []) -> Role;
check_status(Role, [ Bids = [_ | _] | Rest]) ->
    case holiday_lib:get_open_holiday_list(Bids) of
        HolidayList = [_ | _] ->
            NRole = init_son_data(Role, HolidayList),
            check_status(NRole, Rest);
        _ ->
            check_status(Role, Rest)
    end.

%% @doc 初始化子活动数据
init_son_data(Role, []) -> Role;
init_son_data(Role, [Holiday | T]) ->
    NRole = init_son_data(Role, Holiday),
    init_son_data(NRole, T);
init_son_data(Role = #role{lev = Lev}, Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = TBid, reward = [{_PackageId, Reward}]}) when TBid =:= ?hd_1008_charge_fund ->
    {IsActivate, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    %% 无论是否充值都先激活了
    Fun =
        fun(I, L) ->
            Aim = element(1, I),
            case lists:keyfind(Aim, 1, GetAimList) of
                false when Lev >= Aim -> [{Aim, ?holiday_status_act} | L];
                false -> L;
                Temp -> [Temp|L]
            end
        end,
    NewGetAimList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    holiday_lib:set_tv_val(CampId, Role, {IsActivate, NewGetAimList}, ExpireSec);
init_son_data(Role = #role{m_break_egg = #m_break_egg{camp_id = OldCampId, egg_type = EggType}}, #holiday{camp_id = CampId, tbid = ?hd_3024_func_break_egg}) ->
    if
        CampId =/= OldCampId orelse EggType =:= [] ->  %% 初始化数据
            EggTypeL = holiday_break_egg:init_egg_type(),
            Role#role{m_break_egg = #m_break_egg{camp_id = CampId, egg_type = EggTypeL}};
        true -> Role
    end;
init_son_data(Role, Holiday = #holiday{tbid = ?hd_7007_func_boss_new}) ->
    NRole = holiday_boss_new:do_ref_round(Role, Holiday),
    NRole;
init_son_data(Role, Holiday) ->
    holiday_ico:push_ico(Role, Holiday),
    Role.

%% @doc 关闭子活动
close_son_data(Role, []) -> Role;
close_son_data(Role, [Holiday | T]) ->
    NRole = case holiday_lib:is_open(Holiday) of
                false ->
                    close_son_data(Role, Holiday);
                _ ->
                    Role
            end,
    close_son_data(NRole, T);
close_son_data(Role, Holiday) ->
    holiday_ico:close(Role, Holiday),
    Role.

%% 加载总活动
load_data_total([], Role, SrvId, Now) ->
    ForeverL = holiday_role_data:list_son(0),   % 永久活动
    %% SonL = holiday_role_data:list_son(102),     % 102以子活动时间为准，已配在总活动中，所以这里可注释
    load_data_son(ForeverL, Role, SrvId, Now);
load_data_total([Total = #holiday_total{id = TotalId, start_time = ST, end_time = ET, status = ?true} | T], Role, SrvId, Now) ->
    StartTime = parse_time(ST, Role),
    EndTime = parse_time(ET, Role),
    NewRole =
        case Now >= StartTime andalso (EndTime =:= 0 orelse Now < EndTime) of
            true -> %% 开启状态
                NewTotal = Total#holiday_total{start_time = StartTime, end_time = EndTime},
                NRole = load_data_son(holiday_role_data:list_son(TotalId), Role, SrvId, Now),
                put(?holiday_role_cache, [NewTotal | get(?holiday_role_cache)]),
                NRole;
            _ -> %% 关闭
                Role
        end,
    load_data_total(T, NewRole, SrvId, Now);
load_data_total([_ | T], Role, SrvId, Now) ->
    load_data_total(T, Role, SrvId, Now).

%% 加载子活动
load_data_son([], Role, _SrvId, _Now) -> Role;
load_data_son([CampId | T], Role = #role{platform = Platform}, SrvId, Now) ->
    Holiday = #holiday{bid = Bid, condition = Condition, hide_srv_ids = HideSrvIds} = holiday_role_data:get(CampId),
    {StartTime, EndTime} = parse_son_time(Holiday, Role),
    %% ?DEBUG("[~ts]活动[CampId:~w][ST:~w][~w][ET:~w][~w]", [Role#role.name, CampId, Holiday#holiday.start_time, StartTime, Holiday#holiday.end_time, EndTime]),
    L = [<<"9377">>,<<"9377ios">>,<<"tanwan">>,<<"icebird">>],
    Flag = lists:member(Platform, L),
    NewRole =
        case Now >= StartTime andalso (EndTime =:= 0 orelse Now < EndTime) andalso (not lists:member(SrvId, HideSrvIds)) of
            _ when Bid < 990000 orelse Bid >= 9990000 ->
                ?DEBUG("[~ts]活动[~w]配置错误[CampId:~w],请检查", [Role#role.name, Bid, CampId]),
                Role;
            _ when Bid == 993043 andalso Flag->
                Role;
            true -> %% 开启状态
                case role_cond:check(Condition, Role) of
                    true ->                     % 只有满足条件的，才能返回时间处理完后的NRole
                        NewHoliday = #{camp_id => CampId, start_time => StartTime, end_time => EndTime},
                        put(?holiday_role_son_cache, (get(?holiday_role_son_cache))#{Bid=>NewHoliday}),
                        NRole = set_last_time_var(Holiday, {StartTime, EndTime}, Role),
                        ?DEBUG("~ts,活动开启:campid=~w, bid=~w", [Role#role.name, CampId, Bid]),
                        NRole;
                    {false, #condition{msg = _Msg, label = lev, val = NeedVal}} ->
                        put(holiday_cond_lev, min(util:get(holiday_cond_lev, 9999), NeedVal)),
                        ?DEBUG("[~ts]不满足活动[CampId:~w]开放条件:~ts", [Role#role.name, CampId, _Msg]),
                        Role;
                    {false, #condition{msg = _Msg, label = charge_sum, val = NeedVal}} ->
                        put(holiday_cond_charge_sum, min(util:get(holiday_cond_charge_sum, 999999), NeedVal)),
                        ?DEBUG("[~ts]不满足活动[CampId:~w]开放条件:~ts", [Role#role.name, CampId, _Msg]),
                        Role;
                    {false, #condition{msg = _Msg}} ->
                        ?DEBUG("[~ts]不满足活动[CampId:~w]开放条件:~ts", [Role#role.name, CampId, _Msg]),
                        Role;
                    _Err ->
                        ?DEBUG("[~ts]不满足活动[CampId:~w]开放条件:~w", [Role#role.name, CampId, _Err]),
                        Role
                end;
            _ -> Role
        end,
    load_data_son(T, NewRole, SrvId, Now).

%% @doc 获取注册天数
reg_day(#role{misc = #role_misc{reg_zero_time = RegZeroTime}}, Now) ->
    max(Now - RegZeroTime, 0) div ?day_s + 1.

%% @doc 时间转换
parse_time({open_day, Day}, _Role) -> date:unixtime({zero, game_lib:server_open_time(ms)}) + ?day_s(Day - 1);
parse_time({open_day, Day, OffSetSec}, _Role) -> date:unixtime({zero, game_lib:server_open_time(ms)}) + ?day_s(Day - 1) + OffSetSec;
parse_time({reg_day, Day}, #role{misc = #role_misc{reg_zero_time = RegZeroTime}}) -> RegZeroTime + ?day_s(Day - 1);
parse_time({reg_day, Day, OffSetSec}, #role{misc = #role_misc{reg_zero_time = RegZeroTime}}) -> RegZeroTime + ?day_s(Day - 1) + OffSetSec;
parse_time(T, _Role) when is_integer(T) -> T;
parse_time(T, _Role) -> date:parse_time(T) - holiday_mgr:get_holiday_sec().

%% @doc 解析子活动开启和关闭时间
parse_son_time(#holiday{start_time = first_time, end_time = {last_day, Day}, camp_id = CampId}, Role) ->
    ST = var:get_var(Role, timeout, {holiday_first_time, CampId}, undefined),
    Offset = ?day_s(Day) - holiday_mgr:get_holiday_sec(),
    case ST =:= undefined of
        false ->
            EndTime = ST + Offset,
            {ST, EndTime};
        true ->
            Zero = date:unixtime(zero),
            EndTime = Zero + Offset,
            {Zero, EndTime}
    end;
parse_son_time(#holiday{start_time = ST, end_time = ET}, Role) ->
    StartTime = parse_time(ST, Role),
    EndTime = parse_time(ET, Role),
    {StartTime, EndTime}.

%% @doc 设置活动持续时间变量
set_last_time_var(#holiday{start_time = first_time, end_time = {last_day, _Day}, camp_id = CampId}, {StartTime, EndTime}, Role) ->
    var:set_var(Role, {timeout, EndTime + ?day_s(2)}, {holiday_first_time, CampId}, StartTime);
set_last_time_var(_Holiday, _SonTime, Role) ->
    Role.

%% @doc 检查活动状态
check_ico_status(Role, [I | T]) ->
    check_ico_status(Role, I),
    check_ico_status(Role, T);
check_ico_status(Role, {Ico, Bids = [?hd_91029_charge_gift]}) ->
    case holiday_lib:get_open_holiday(Role, Bids) of
        #holiday{end_time = EndTime} ->
            activity_self:set_activity(push, Ico, ?activity_status_start, [EndTime]);
        _ -> activity_self:set_activity(push, Ico, ?activity_status_end, [0])
    end;
check_ico_status(_Role, {Ico, Bids}) ->
    case holiday_lib:get_open_holiday(Bids) of
        #holiday{end_time = EndTime} ->
            activity_self:set_activity(push, Ico, ?activity_status_start, [EndTime]);
        _ -> activity_self:set_activity(push, Ico, ?activity_status_end, [0])
    end;
check_ico_status(_Role, _) -> ok.

%% @doc 0点刷新处理的活动列表
zero_flush_holiday([], _BidL, _Role, Acc) -> Acc;
zero_flush_holiday([CampId | CampIdRest], BidL, Role, Acc) ->
    case holiday_lib:get_holiday_data(CampId) of
        Holiday = #holiday{bid = Bid} ->
            case lists:member(Bid, BidL) of
                true ->
                    NHoliday = case holiday_lib:get_open_holiday(Bid) of
                                   OpenHoliday = #holiday{camp_id = CampId} ->
                                       OpenHoliday;
                                   _ ->
                                       TBid = holiday_lib:get_tbid(Bid),
                                       {StartTime, EndTime} = parse_son_time(Holiday, Role),
                                       Holiday#holiday{tbid = TBid, start_time = StartTime, end_time = EndTime}
                               end,
                    zero_flush_holiday(CampIdRest, BidL, Role, [NHoliday | Acc]);
                false ->
                    zero_flush_holiday(CampIdRest, BidL, Role, Acc)
            end;
        _ ->
            case holiday_lib:get_expire_holiday(CampId) of
                Holiday = #holiday{} ->
                    zero_flush_holiday(CampIdRest, BidL, Role, [Holiday | Acc]);
                _ ->
                    zero_flush_holiday(CampIdRest, BidL, Role, Acc)
            end
    end.
