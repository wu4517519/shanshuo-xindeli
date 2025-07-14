%%----------------------------------------------------
%% 砸蛋
%%
%% @author 
%%----------------------------------------------------
-module(holiday_break_egg).
-export([
    init/0
    ,init_egg_type/0
    ,refresh/1
    ,break/2
    ,auto_break/1
    ,buy/2
    ,push_base/1
    ,get_log/2
    ,gm_test_refresh/3
]).
-include("common.hrl").
-include("role.hrl").
-include("break_egg.hrl").
-include("var.hrl").
-include("holiday.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("link.hrl").
-include("trigger.hrl").

%% 初始化
-spec init() -> #m_break_egg{}.
init() -> #m_break_egg{}.

%% 初始化第一次的蛋, 必定有一个极品蛋
-spec init_egg_type() -> list().
init_egg_type() ->
    [{EggId, util:if_true(EggId =:= ?egg_refresh_num, ?egg_type_perfect, ?egg_type_ordinary), ?false, []} || EggId <- lists:seq(1, ?egg_refresh_num)].

%% 刷新
-spec refresh(#role{}) -> {ok, #role{}} | {false, bitstring()}.
refresh(Role = #role{m_break_egg = MBreakEgg = #m_break_egg{lucky = Lucky}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg]) of
        #holiday{} ->
            Free = var:get_var(Role, day, ?var_day_holiday_break_egg_free, 0),
            case Free < ?egg_break_free_num of
                true ->
                    {IsPerfect, NewEggTypeL} = do_refresh(?egg_refresh_num, Lucky, ?false, []),
                    NewLucky = util:if_true(IsPerfect =:= ?true, 0, Lucky),
                    Role1 = Role#role{m_break_egg = MBreakEgg#m_break_egg{lucky = NewLucky, egg_type = NewEggTypeL}},
                    NRole = var:set_var(Role1, day, ?var_day_holiday_break_egg_free, Free + 1),
                    push_base(NRole),
                    {ok, NRole};
                _ ->
                    Loss = format:val_to_loss([{?assets_gold, break_egg_data:get_const(refresh_gold)}], refresh_break_egg),
                    case role_gain:do_notice(Role, Loss) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            {IsPerfect, NewEggTypeL} = do_refresh(?egg_refresh_num, Lucky, ?false, []),
                            NewLucky = util:if_true(IsPerfect =:= ?true, 0, Lucky),
                            NRole = Role1#role{m_break_egg = MBreakEgg#m_break_egg{lucky = NewLucky, egg_type = NewEggTypeL}},
                            log:log_gain(Loss, Role, NRole, ?LS("运营活动_砸蛋活动"), util:fbin("刷新砸蛋 刷出了~w，幸运值~w", [NewEggTypeL, Lucky])),
                            push_base(NRole),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.
do_refresh(0, _Lucky, IsPerfect, EggTypeL) ->
    EggTypeLT = util:shuffle(EggTypeL),
    Fun = fun({_, EggType, Status, Reward}, {NewId, Acc}) ->
            {NewId + 1, [{NewId, EggType, Status, Reward} | Acc]}
        end,
    {_, NewEggTypeL} = lists:foldl(Fun, {1, []}, EggTypeLT),
    {IsPerfect, NewEggTypeL};
do_refresh(Id, Lucky, IsPerfect, EggTypeL) ->
    EggType = case IsPerfect =:= ?true of
                  true -> ?egg_type_ordinary;
                  _ ->
                      Rate = break_egg_data:perfect_rate(Lucky),
                      util:if_true(util:rand_per_mille(Rate), ?egg_type_perfect, ?egg_type_ordinary)
              end,
    NewIsPerfect = util:if_true(EggType =:= ?egg_type_perfect, ?true, IsPerfect),
    NewEggTypeL = [{Id, EggType, ?false, []} | EggTypeL],
    do_refresh(Id - 1, Lucky, NewIsPerfect, NewEggTypeL).

%% 砸蛋
-spec break(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
break(Role = #role{name = Name, link = #link{conn_pid = ConnPid}, lev = Lev, m_break_egg = MBreakEgg = #m_break_egg{logs = Logs, egg_type = EggTypeL, last_list = LastList, each_list = EachList, break_time = BreakTime, lucky = Lucky}}, EggId) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg]) of
        #holiday{camp_id = CampId} ->
            case lists:keyfind(EggId, 1, EggTypeL) of
                {_, _, ?true, _} ->
                    {false, ?T("已打开")};
                {_, EggType, ?false, _} ->
%%                    {_, HasCount} = package:count(by_base_id, break_egg_data:get_const(item_bid), Role#role.p_bag),
%%                    GL = case HasCount >= 1 of
%%                             true ->
%%                                 format:val_to_loss([{break_egg_data:get_const(item_bid), 1}], break_egg);
%%                             _ ->
%%                                 LossT = format:val_to_loss([{?assets_gold, break_egg_data:get_const(item_price)}], break_egg),
%%                                 GainT = format:val_to_gain([{?assets_hero_exp, break_egg_data:get_const(give_exp)}], break_egg),
%%                                 LossT ++ GainT
%%                         end,
                    GL = format:val_to_loss([{break_egg_data:get_const(item_bid), 1}], break_egg),
                    case role_gain:do(Role, GL) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            SrvEnvInfo = holiday_break_egg_mgr:call({get_env_info, CampId}),
                            {NewLastList, NewEachList, EggTypeLT, NewBreakTime, RandData} = do_break(EggId, EggType, EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo),
                            Fun = fun({_, _, ?true, _}) -> true;
                                     (_) -> false
                                  end,
                            {IsPerfect, NewEggTypeL} = case lists:all(Fun, EggTypeLT) of
                                              true ->
                                                  do_refresh(?egg_refresh_num, Lucky + 1, ?false, []);
                                              _ ->
                                                  {?false, EggTypeLT}
                                          end,
                            NewLucky = util:if_true(IsPerfect =:= ?true, 0, Lucky + 1),
                            Id = RandData#break_egg_data.id,
                            Reward = RandData#break_egg_data.rewards,
                            Gain = format:val_to_gain(Reward, break_egg),
                            AddLogs = [{Name, IdT, NumT}|| {IdT, NumT} <- Reward],
                            NewLogs = lists:sublist(Reward ++ Logs, ?egg_max_log),
                            case role_gain:do_notice(Role1, Gain) of
                                {false, #gain{msg = Msg}} ->
                                    ?ERR("【~ts】按现在的道具背包应该不会出现获取不了的情况【~w】", [Role#role.name, RandData]),
                                    {false, Msg};
                                {ok, Role2} ->
                                    holiday_break_egg_mgr:info({add, Id}),
                                    case RandData#break_egg_data.is_notice of
                                        ?true -> holiday_break_egg_mgr:info({add_log, ConnPid, AddLogs});
                                        _ -> skip
                                    end,
                                    Role3 = Role2#role{m_break_egg = MBreakEgg#m_break_egg{egg_type = NewEggTypeL, last_list = NewLastList, each_list = NewEachList, break_time = NewBreakTime, lucky = NewLucky, logs = NewLogs}},
                                    NRole = role_trigger:fire(#evt_holiday_break_egg{count = 1}, Role3),
                                    log:log_gain(GL ++ Gain, Role, NRole, ?LS("运营活动_砸蛋活动"), util:fbin("砸蛋 Id:~w,类型:~w", [EggId, EggType])),
                                    push_base(NRole),
                                    {ok, NRole}
                            end
                    end;
                _ ->
                    {false, ?T("目标不存在")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 全部砸蛋
-spec auto_break(#role{}) -> {false, bitstring()} | {ok, #role{}}.
auto_break(Role = #role{name = Name, link = #link{conn_pid = ConnPid}, lev = Lev, m_break_egg = MBreakEgg = #m_break_egg{egg_type = EggTypeL, last_list = LastList, each_list = EachList, break_time = BreakTime, lucky = Lucky, logs = Logs}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg]) of
        #holiday{camp_id = CampId} ->
            EggIds = [EggId || {EggId, _, ?false, _} <- EggTypeL],
            Num = length(EggIds),
            case Num > 0 of
                true ->
%%                    {_, HasCount} = package:count(by_base_id, break_egg_data:get_const(item_bid), Role#role.p_bag),
%%                    GL = case HasCount >= Num of
%%                             true ->
%%                                 format:val_to_loss([{break_egg_data:get_const(item_bid), Num}], break_egg);
%%                             _ ->
%%                                 LossT = format:val_to_loss([{?assets_gold, break_egg_data:get_const(item_price) * Num}], break_egg),
%%                                 GainT = format:val_to_gain([{?assets_hero_exp, break_egg_data:get_const(give_exp) * Num}], break_egg),
%%                                 LossT ++ GainT
%%                         end,
                    GL = format:val_to_loss([{break_egg_data:get_const(item_bid), Num}], break_egg),
                    case role_gain:do(Role, GL) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            SrvEnvInfo = holiday_break_egg_mgr:call({get_env_info, CampId}),
                            {NewLastList, NewEachList, _EggTypeLT, NewBreakTime, RandDataList} = do_break_list(EggIds, EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo, []),
                            Reward = lists:flatten([RewardT || #break_egg_data{rewards = RewardT} <- RandDataList]),
                            AddServerLogs = [{Name, ItemIdT, NumT} || #break_egg_data{is_notice = ?true, rewards = [{ItemIdT, NumT} | _]} <- RandDataList],
                            NewLogs = lists:sublist(Reward ++ Logs, ?egg_max_log),
                            Gain = format:val_to_gain(Reward, break_egg),
                            {IsPerfect, NewEggTypeL} = do_refresh(?egg_refresh_num, Lucky + Num, ?false, []),
                            NewLucky = util:if_true(IsPerfect =:= ?true, 0, Lucky + Num),
                            case role_gain:do_notice(Role1, Gain) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role2} ->
                                    Ids = [IdT || #break_egg_data{id = IdT} <- RandDataList],
                                    holiday_break_egg_mgr:info({add_list, Ids}),
                                    case AddServerLogs of
                                        [_ | _] -> holiday_break_egg_mgr:info({add_log, ConnPid, AddServerLogs});
                                        _ -> skip
                                    end,
                                    Role3 = Role2#role{m_break_egg = MBreakEgg#m_break_egg{egg_type = NewEggTypeL, last_list = NewLastList, each_list = NewEachList, break_time = NewBreakTime, lucky = NewLucky, logs = NewLogs}},
                                    NRole = role_trigger:fire(#evt_holiday_break_egg{count = Num}, Role3),
                                    log:log_gain(GL ++ Gain, Role, NRole, ?LS("运营活动_砸蛋活动"), util:fbin("全部砸蛋 Ids:~w, 类型:~w", [EggIds, EggTypeL])),
                                    push_base(NRole),
                                    {ok, NRole}
                            end
                    end;
                _ ->
                    {false, ?T("没有可以打开的蛋")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

do_break_list([], NewEggTypeL, _Lev, NewBreakTime, NewEachList, NewLastList, _SrvEnvInfo, RandDataList) ->
    {NewLastList, NewEachList, NewEggTypeL, NewBreakTime, RandDataList};
do_break_list([EggId | Other], EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo, RandDataList) ->
    case lists:keyfind(EggId, 1, EggTypeL) of
        {_, EggType, ?false, _} ->
            {NewLastList, NewEachList, NewEggTypeL, NewBreakTime, RandData} = do_break(EggId, EggType, EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo),
            do_break_list(Other, NewEggTypeL, Lev, NewBreakTime, NewEachList, NewLastList, SrvEnvInfo, [RandData | RandDataList]);
        _ ->
            do_break_list(Other, EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo, RandDataList)
    end.
do_break(EggId, EggType, EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo) ->
    RandList = case EggType of
                   ?egg_type_perfect -> break_egg_data:perfect_rand_list();
                   _ -> break_egg_data:ordinary_rand_list()
               end,
    RandList0 = [D || D = #break_egg_data{lev_min = LevMin, lev_max = LevMax, time_min = TimeMin, time_max = TimeMax} <- RandList,
        LevMin == 0 orelse Lev >= LevMin, LevMax == 0 orelse Lev =< LevMax, TimeMin == 0 orelse BreakTime >= TimeMin, TimeMax == 0 orelse BreakTime =< TimeMax],
    RandList1 = check_egg_limit(EachList, RandList0),
    RandList2 = check_egg_srv_limit(SrvEnvInfo, RandList1),
    RandList3 = check_egg_not_hit(RandList2, [], LastList, BreakTime),
    RandData = case check_egg_must_after_m_times(RandList3, [], LastList, BreakTime) of
                   RandListT = [_ | _] ->
                       util:rand_list(RandListT);
                   _ ->
                       util:rand_list(RandList3, #break_egg_data.rate)
               end,
    Id = RandData#break_egg_data.id,
    Reward = RandData#break_egg_data.rewards,
    NewBreakTime = BreakTime + 1,
    OldCount = case lists:keyfind(Id, 1, EachList) of
                   {Id, CountT} -> CountT;
                   _ -> 0
               end,
    NewLastList = lists:keystore(Id, 1, LastList, {Id, NewBreakTime}),
    NewEachList = lists:keystore(Id, 1, EachList, {Id, OldCount + 1}),
    NewEggTypeL = lists:keystore(EggId, 1, EggTypeL, {EggId, EggType, ?true, Reward}),
    {NewLastList, NewEachList, NewEggTypeL, NewBreakTime, RandData}.

%% 购买砸蛋锤子
-spec buy(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
buy(_, _) -> {false, ?T("暂时无法购买")}.
%%buy(Role, Num) ->
%%    case holiday_lib:get_open_holiday(Role, [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg]) of
%%        #holiday{} ->
%%            case Num > 0 of
%%                true ->
%%                    Loss = format:val_to_loss([{?assets_gold, break_egg_data:get_const(item_price) * Num}], break_egg),
%%                    Gain = format:val_to_gain([{break_egg_data:get_const(item_bid), Num}, {?assets_hero_exp, break_egg_data:get_const(give_exp) * Num}], break_egg),
%%                    GL = Gain ++ Loss,
%%                    case role_gain:do_notice(Role, GL) of
%%                        {false, #gain{msg = Msg}} ->
%%                            {false, Msg};
%%                        {false, #loss{msg = Msg}} ->
%%                            {false, Msg};
%%                        {ok, NRole} ->
%%                            log:log_gain(GL, Role, NRole, ?LS("运营活动_砸蛋活动"), util:fbin("购买砸蛋锤子数量~w", [Num])),
%%                            {ok, NRole}
%%                    end;
%%                _ ->
%%                    {false, ?T("请选择购买数量")}
%%            end;
%%        _ ->
%%            {false, ?T("活动未开启")}
%%    end.

%% 判断活动期间内限制次数
check_egg_limit([], RandList) ->
    RandList;
check_egg_limit([{RandId, Count}|LimitList], RandList) ->
    case lists:keyfind(RandId, #break_egg_data.id, RandList) of
        #break_egg_data{role_max = LimitCount} when LimitCount =/= 0 andalso Count>=LimitCount ->
            check_egg_limit(LimitList, lists:keydelete(RandId, #break_egg_data.id, RandList));
        _ ->
            check_egg_limit(LimitList, RandList)
    end.

%% 判断活动期间内服务器限制次数
check_egg_srv_limit([], RandList) ->
    RandList;
check_egg_srv_limit([{RandId, Count}|LimitList], RandList) ->
    case lists:keyfind(RandId, #break_egg_data.id, RandList) of
        #break_egg_data{srv_max = LimitCount} when LimitCount =/= 0 andalso Count>=LimitCount ->
            check_egg_srv_limit(LimitList, lists:keydelete(RandId, #break_egg_data.id, RandList));
        _ ->
            check_egg_srv_limit(LimitList, RandList)
    end.

%% 判断活动期间内抽中后M次不出的
check_egg_not_hit([], RandList, _LastList, _BreakTime) ->
    RandList;
check_egg_not_hit([D = #break_egg_data{hit_must_not_after_m_times = 0} | Other] ,RandList, LastList, BreakTime) ->
    check_egg_not_hit(Other, [D | RandList], LastList, BreakTime);
check_egg_not_hit([D = #break_egg_data{id = Id, hit_must_not_after_m_times = HitNotMTimes} | Other] ,RandList, LastList, BreakTime) ->
    LastTime = case lists:keyfind(Id, 1, LastList) of
                   {_, LastTimeT} -> LastTimeT;
                   _ -> 0
    end,
    case BreakTime - LastTime > HitNotMTimes of
        true -> check_egg_not_hit(Other, [D | RandList], LastList, BreakTime);
        _ -> check_egg_not_hit(Other, RandList, LastList, BreakTime)
    end.

check_egg_must_after_m_times([], RandList, _LastList, _BreakTime) ->
    RandList;
check_egg_must_after_m_times([#break_egg_data{not_hit_must_after_n_times = 0} | Other], RandList, LastList, BreakTime) ->
    check_egg_must_after_m_times(Other, RandList, LastList, BreakTime);
check_egg_must_after_m_times([D = #break_egg_data{id = Id, not_hit_must_after_n_times = MustAfterMTimes} | Other] ,RandList, LastList, BreakTime) ->
    LastTime = case lists:keyfind(Id, 1, LastList) of
                   {_, LastTimeT} -> LastTimeT;
                   _ -> 0
               end,
    case BreakTime - LastTime > MustAfterMTimes of
        true -> check_egg_must_after_m_times(Other, [D | RandList], LastList, BreakTime);
        _ -> check_egg_must_after_m_times(Other, RandList, LastList, BreakTime)
    end.

%% 推送基本情况
-spec push_base(#role{}) -> ok.
push_base(Role = #role{m_break_egg = #m_break_egg{lucky = Lucky, egg_type = EggTypeL}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg]) of
        #holiday{end_time = EndTime} ->
            Free = var:get_var(Role, day, ?var_day_holiday_break_egg_free, 0),
            sys_conn:pack_send(16680, {Lucky, max(0, ?egg_break_free_num - Free), EndTime, EggTypeL});
        _ ->
            skip
    end,
    ok.

%% @doc 获取日志数据
get_log(_Role, 2) ->
    holiday_break_egg_mgr:get_log();
get_log(#role{name = Name, m_break_egg = #m_break_egg{logs = List}}, _) ->
    [{Name, IdT, NumT} || {IdT, NumT} <- List].

%% GM命令测试远航刷新
gm_test_refresh(Role, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role = #role{lev = Lev, m_break_egg = MBreakEgg = #m_break_egg{egg_type = EggTypeL, last_list = LastList, each_list = EachList, break_time = BreakTime, lucky = Lucky}}, Num, Result) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3024_func_break_egg, ?hd_93024_func_break_egg, ?hd_993024_func_break_egg]) of
        #holiday{camp_id = CampId} ->
            Fun = fun(#break_egg_data{id = Bid}, BidL) ->
                {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
                NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
                NewBidL
            end,
            SrvEnvInfo = holiday_break_egg_mgr:call({get_env_info, CampId}),
            EggIds = [EggId || {EggId, _, ?false, _} <- EggTypeL],
            {NewLastList, NewEachList, _EggTypeLT, NewBreakTime, RandDataList} = do_break_list(EggIds, EggTypeL, Lev, BreakTime, EachList, LastList, SrvEnvInfo, []),
            {IsPerfect, NewEggTypeL} = do_refresh(?egg_refresh_num, Lucky + 6, ?false, []),
            NewLucky = util:if_true(IsPerfect =:= ?true, 0, Lucky + 6),
            Ids = [IdT || #break_egg_data{id = IdT} <- RandDataList],
            holiday_break_egg_mgr:info({add_list, Ids}),
            NRole = Role#role{m_break_egg = MBreakEgg#m_break_egg{egg_type = NewEggTypeL, last_list = NewLastList, each_list = NewEachList, break_time = NewBreakTime, lucky = NewLucky}},
            NewResult = lists:foldl(Fun, Result, RandDataList),
            gm_test_refresh(NRole, Num - 1, NewResult);
        _ ->
            {false, ?T("活动未开启")}
    end.
