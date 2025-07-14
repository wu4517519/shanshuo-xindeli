%%----------------------------------------------------
% 排行榜类活动
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule_rank).
-export([
    fire/3
    ,zero_flush/2
    ,qry/2
    ,take/4
    ,init/1
    ,apply_reward/2
    ,clear_rank/1
    ,pack/3
    ,rank_type/1
    ,get_rank_award/2
    ,do_ref_clear_rank/0
    ,gm_send_mail/0
    ,gm_send_mail/1
    ,gm_cancel_timer/0
    ,gm_cancel_timer/1
]).
-export([
    merge_apply_reward/1
    ,hd_7004_2019_12_17/1
    ,hd_7009_2020_02_18/1
    ,repair_7009/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("rank.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("gain.hrl").
-include("adventure.hrl").
-include("var.hrl").

%% @doc 2019-12-17远征活动清除处理
hd_7004_2019_12_17(Role = #role{id = Id, m_var = #m_var{timeout_vars = TimeOutVars}}) ->
    case sys_env:get(hd_7004_2019_12_17) of
        {_CampIdTemp, _} ->
            case var:get_var(Role, other, ?var_other_hd_7004_2019_12_17, ?false) of
                ?false ->
                    Now = date:unixtime(),
                    CampIds = [4007,15002,19012,24011,28009,32009,36010,40009,44009,46071,48028,49309],
                    case [Data|| Data =  {{holiday, CampIdT}, {T, {Val1, Val2, Lists}}} <- TimeOutVars, lists:member(CampIdT, CampIds)] of
                        [{{_, CampId}, {T, {Val1, Val2, Lists}}}|_] when (T - ?day_s(2) + 1) >= 1576722642 ->
                            case lists:keyfind({holiday, CampId}, 1, TimeOutVars) of
                                {_, {0, {_, _, _}}} -> {ok, Role};
                                {_, {T, {Val1, Val2, Lists}}} when T > 0 ->
                                    case holiday_lib:get_holiday_data(CampId) of
                                        #holiday{bid = Bid, reward = [Reward, _]} when Bid == ?hd_97004_rank_expedition ->
                                            Fun = fun({Aim, _NeedCount, Award, _BStr}, {Acc, Acc2}) ->
                                                case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
                                                    ?holiday_status_after -> {Acc, [{Aim, ?holiday_status_after} | Acc2]};
                                                    _ ->
                                                        {item_lib:merge(Award, Acc), [{Aim, ?holiday_status_after} | Acc2]}
                                                end
                                                  end,
                                            {Award, NewLists} = lists:foldl(Fun, {[], []}, Reward),
                                            Title = ?T("远征精英活动补发奖励"),
                                            Content = ?T("亲爱的冒险者大人：\n   新上线的位面谜踪活动将会替代远征精英活动来陪伴冒险者大人的冒险之旅，因此冒险大陆对正在开启远征活动的区服作出以下补偿方案：\n
    1、您的区服已开启远征精英活动，且您已参与当期远征精英活动，将会在版本更新后收到活动奖励邮件补偿（已领取的奖励不参与）\n
    2、版本更新后，远征排行榜会进行结算并实时取排行榜数据，发放排行榜结算奖励邮件\n
    附件是您在远征精英活动中未领取的活动奖励，请注意查收"),
                                            {MailAssets, MailItems} = format:split_assets_items(Award),
                                            Mail = {Title, Content, MailAssets, MailItems,  Title},
                                            {ok, NRole} = mail:add(Role, Mail),
                                            NewRole = var:set_var(NRole, {timeout, 0}, {holiday, CampId}, {Val1, Val2, NewLists}),
                                            NewRole2 = var:set_var(NewRole, other, ?var_other_hd_7004_2019_12_17, ?true),
                                            ?INFO("玩家~w领取了远征精英活动补发奖励：~w,~w", [Id, Lists, Award]),
                                            {ok, NewRole2};
                                        _ ->
                                            ?ERR("处理失败，远征活动数据被删了:~w", [CampId]),
                                            {ok, Role}
                                    end;
                                _ -> {ok, Role}
                            end;
                        _ ->
                            ?INFO("玩家~w远征精英活动补发奖励出错：~w", [Id, [Data|| Data =  {{holiday, CampIdT}, {T, {Val1, Val2, Lists}}} <- TimeOutVars, lists:member(CampIdT, CampIds)]]),
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 2020-02-20修复位面提前结算bug
repair_7009(Role = #role{id = Id, m_var = #m_var{timeout_vars = TimeOutVars}}, Count) ->
    CampIds = [4008,15000,19014,24015,28015,32016,36020,40020,44020,46080,48040,49320,49628,49848],
    case [Data|| Data =  {{holiday, CampIdT}, {_, {_, _}}} <- TimeOutVars, lists:member(CampIdT, CampIds)] of
        [{{_, CampId}, {T, {Val1, Lists}}}|_] when (T - ?day_s(2)) > 1582164000 andalso (T - ?day_s(2)) < 1582855200 ->
            case holiday_lib:get_holiday_data(CampId) of
                #holiday{bid = Bid, reward = [Reward, _]} when Bid == ?hd_97009_rank_secret_dun ->
                    Fun =
                        fun({Aim, NeedCount, _Award, _BStr}, Acc) ->
                            case NeedCount =< Count of
                                true ->
                                    [{Aim, ?holiday_status_act} | Acc];
                                _ ->
                                    Acc
                            end
                        end,
                    NewList = lists:foldl(Fun, [], Reward),
                    NewRole = var:set_var(Role, {timeout, T}, {holiday, CampId}, {Count, NewList}),
                    rank_listener:handle(secret_dun, NewRole, #{time => date:unixtime(), count => Count}),
                    ?INFO("玩家~w修复了位面谜踪活动数据。原数据：~w，正确数据：~w", [Id, {Val1, Lists}, {Count, NewList}]),
                    {ok, NewRole};
                _ ->
                    ?INFO("玩家~w位面谜踪活动补发奖励出错。找不到活动~w", [Id, CampId]),
                    {ok, Role}
            end;
        _ ->
            ?INFO("玩家~w位面谜踪活动补发奖励出错。找不到数据", [Id]),
            {ok, Role}
    end.

%% @doc 2020-02-18位面改版活动期间结算
hd_7009_2020_02_18(Role = #role{id = Id = {_, Sid}, m_var = #m_var{timeout_vars = TimeOutVars}}) ->
    case sys_env:get(hd_7009_2020_02_18) of
        {_CampIdTemp, _} ->
            case var:get_var(Role, other, ?var_other_hd_7009_2020_02_18, ?false) of
                ?false ->
                    MlfSids = [<<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>],
                    MlfFlag = lists:member(Sid, MlfSids),
                    CampIds = [4008,15000,19014,24015,28015,32016,36020,40020,44020,46080,48040,49320,49628,49848],
                    NRole1 = var:set_var(Role, other, ?var_other_hd_7009_2020_02_18, ?true),
                    case [Data|| Data =  {{holiday, CampIdT}, {T, {Val1, Lists}}} <- TimeOutVars, lists:member(CampIdT, CampIds)] of
                        [{{_, CampId}, {T, {Val1, Lists}}}|_] when MlfFlag =:= false andalso (T - ?day_s(2)) > 1582164000 andalso (T - ?day_s(2)) < 1582855200 ->
                            case lists:keyfind({holiday, CampId}, 1, TimeOutVars) of
                                {_, {0, {_, _}}} -> {ok, NRole1};
                                {_, {T, {Val1, Lists}}} when T > 0 ->
                                    case holiday_lib:get_holiday_data(CampId) of
                                        #holiday{bid = Bid, reward = [Reward, _]} when Bid == ?hd_97009_rank_secret_dun ->
                                            Fun = fun({Aim, _NeedCount, Award, _BStr}, Acc) ->
                                                case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
                                                    ?holiday_status_act ->
                                                        item_lib:merge(Award, Acc);
                                                    _ ->
                                                        Acc
                                                end
                                                  end,
                                            AwardList = lists:foldl(Fun, [], Reward),
                                            NRole =
                                            case AwardList of
                                                [_ | _] ->
                                                    Title = ?T("位面谜踪补发邮件"),
                                                    Content = ?T("亲爱的冒险者大人：由于位面玩法已崭新改版，因此提前结算当前的位面谜踪活动，重新开放的位面谜踪活动将延续原位面谜踪的活动时间，以下是您未领取的次数奖励，请查收"),
                                                    {MailAssets, MailItems} = format:split_assets_items(AwardList),
                                                    Mail = {Title, Content, MailAssets, MailItems,  Title},
                                                    {ok, NNRole} = mail:add(NRole1, Mail),
                                                    NNRole;
                                                _ ->
                                                    NRole1
                                            end,
                                            NewRole = var:set_var(NRole, {timeout, T}, {holiday, CampId}, {0, []}),
                                            ?INFO("玩家~w领取了位面谜踪活动补发奖励：~w,~w", [Id, Lists, AwardList]),
                                            {ok, NewRole};
                                        _ ->
                                            ?ERR("处理失败，位面谜踪数据被删了:~w", [CampId]),
                                            {ok, NRole1}
                                    end;
                                _ -> {ok, NRole1}
                            end;
                        _ ->
                            ?INFO("玩家~w位面谜踪活动补发奖励出错：~w", [Id, [Data|| Data =  {{holiday, CampIdT}, {T, {Val1, Lists}}} <- TimeOutVars, lists:member(CampIdT, CampIds)]]),
                            {ok, NRole1}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.


%% @doc 处理运营远航活动配错活动时间,提前开启了,这里处理清除定时器与排行榜 todo 在活动进程执行
gm_cancel_timer() ->
    util:unset_timer({rank_clear,38009}),
    util:unset_timer({rank,38009}),
    clear_rank(36).
gm_cancel_timer(CampId) -> %% @doc 仅仅处理清除定时器与排行榜 todo 在活动进程执行
    util:unset_timer({rank_clear,CampId}),
    util:unset_timer({rank,CampId}).

gm_send_mail() ->
    L = mail_send_data:get(),
    MSid = sys_lib:srv_id(),
    L2 = [{{Rid, Sid}, Rank} || {{Rid, Sid}, Rank}<- L, Sid == MSid],
    case L2 of
        [_|_] ->
            gm_send_mail(L2),
            {do_send, erlang:binary_to_atom(MSid, utf8), length(L2)};
        _ ->
            ok
    end.

gm_send_mail(L) ->
    Fun = fun({RoleId, Rank}) ->
        case holiday_boss_data:rank_reward(Rank) of
            Award = [_ | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("亲爱的冒险者大人，恭喜您在星空试炼中获取了第~ts名的成绩，附件是您的奖励。请注意查收"), [{red, Rank}]),
                Mail = {?T("星空试炼奖励"), Content, MailAssets, MailItems,  ?T("星空试炼奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    ok.

%% 因定时器问题导致的活动排行结束后没有正常清除的bug
do_ref_clear_rank() ->
    do_ref_clear_rank([?rank_holiday_coin_rank, ?rank_holiday_fast_combat_rank, ?rank_holiday_shipping_rank, ?rank_holiday_expedition_rank]).
do_ref_clear_rank([]) ->
    ok;
do_ref_clear_rank([RType | Other]) ->
    Bid = case RType of
            ?rank_holiday_coin_rank -> ?hd_97001_func_coin;
            ?rank_holiday_fast_combat_rank -> ?hd_97002_rank_fast_combat;
            ?rank_holiday_shipping_rank -> ?hd_97003_rank_shipping;
            ?rank_holiday_expedition_rank -> ?hd_97004_rank_expedition;
            _ -> 0
          end,
    case holiday_lib:get_open_holiday(Bid) of
        #holiday{} ->
            do_ref_clear_rank(Other);
        _ ->
            clear_rank(RType),
            do_ref_clear_rank(Other)
    end.

%% @doc 合服提前排行奖励发放处理
-spec merge_apply_reward(#holiday{}) -> ok.
merge_apply_reward(Holiday = #holiday{tbid = TBid, bid = Bid}) ->
    case holiday_lib:get_holiday(Bid) of
        #holiday{end_time = EndTime} ->
            Now = date:unixtime(),
            case EndTime > Now + ?day_s of
                true ->
                    do_reward(Holiday, #{flag => reward}),
                    RankType = case TBid of
                                   ?hd_7001_func_coin -> ?rank_holiday_coin_rank;
                                   ?hd_7002_rank_fast_combat -> ?rank_holiday_fast_combat_rank;
                                   ?hd_7003_rank_shipping -> ?rank_holiday_shipping_rank;
                                   ?hd_7004_rank_expedition -> ?rank_holiday_expedition_rank;
                                   ?hd_7009_rank_secret_dun -> ?rank_secret_dun;
                                   _ -> ?rank_holiday_adventure_rank
                               end,
                    clear_rank(RankType);
                _ ->
                    ?INFO("活动~w已经发了奖励", [Holiday])
            end;
        _ ->
            ?ERR("活动~w已不存在:~w", [Bid, Holiday])
    end.

%% @doc 零点更新
-spec zero_flush(#role{}, #holiday{}) -> #role{}.
zero_flush(Role, Holiday = #holiday{camp_id = CampId, title = Title, end_time = EndTime, bid = Bid, tbid = ?hd_7009_rank_secret_dun, reward = [Reward, _]}) ->
    Now = date:unixtime(),
    {AccVal, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case Now >= EndTime of
        true ->
            Fun = fun({Aim, _, Award, _}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), item_lib:merge(Award,Acc2)};
                    _ ->
                        {Acc1, Acc2}
                end
                  end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Reward),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [_ | _] ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("系统邮件"), []), color:msg(?T("亲爱的冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?LS("位面谜踪补发"), ?day_s + date:unixtime()}),
                        NewRoleT;
                    _ ->
                        NRole
                end,
            NewRole;
        _ ->
            Role
    end;
zero_flush(Role, _Holiday) ->
    Role.

%% @doc 事件触发处理
-spec fire(#holiday{}, #role{}, tuple()) -> {ok, #role{}}.
fire(Holiday = #holiday{camp_id = CampId, end_time = EndTime, bid = Bid, tbid = ?hd_7001_func_coin, reward = [Reward, _]}, Role, #evt_convert{}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewCount = Count + 1,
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
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole2, Bid),
            holiday_lib:push_holiday_one(NewRole2, Bid),
            rank_listener:handle(convert, NewRole2, #{time => Now, count => NewCount}),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, end_time = EndTime, bid = Bid, tbid = ?hd_7002_rank_fast_combat, reward = [Reward, _]}, Role, #evt_dungeon_fast_combat{}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewCount = Count + 1,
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
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole2, Bid),
            holiday_lib:push_holiday_one(NewRole2, Bid),
            rank_listener:handle(fast_combat, NewRole2, #{time => Now, count => NewCount}),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, end_time = EndTime, bid = Bid, tbid = ?hd_7003_rank_shipping, reward = [Reward, _]}, Role, #evt_shipping{}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewCount = Count + 1,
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
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole2, Bid),
            holiday_lib:push_holiday_one(NewRole2, Bid),
            rank_listener:handle(shipping, NewRole2, #{time => Now, count => NewCount}),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, start_time = StartTime, end_time = EndTime, bid = Bid, tbid = ?hd_7004_rank_expedition, reward = [Reward, _]}, Role, #evt_expedition_fight{difficulty = Difficulty, count = AutoCount, is_rank = IsRank}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, RankCount, Lists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of  %% 由于远征增加了难度，此处做版本转换，把领取次数和排行榜次数做区分
                                 {CountT, ListsT} ->
                                     {CountT, CountT, ListsT};
                                 {CountT, RankCountT, ListsT} ->
                                     {CountT, RankCountT, ListsT}
                             end,
            AddCount = if   %% 根据难度增加分数
                           Difficulty =:= 2-> 2;
                           Difficulty =:= 3 -> 3;
                           true -> 1
                       end,
            IsFirstDay = date:is_same_day(Now, StartTime),
            NewRankCount = case IsRank =:= 1 orelse IsFirstDay =/= true of  %% 跨天结算不让上榜
                                true -> RankCount + AddCount * AutoCount;
                                _ -> RankCount
                           end,
            NewCount = Count + AutoCount,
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
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewRankCount, NewList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole2, Bid),
            holiday_lib:push_holiday_one(NewRole2, Bid),
            rank_listener:handle(expedition, NewRole2, #{time => Now, count => NewRankCount}),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, end_time = EndTime, bid = Bid, tbid = ?hd_7005_rank_adventure, reward = [Reward, _]}, Role, #evt_adventure_goto_floor{id = NextId}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, MaxId, MaxNum, Lists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                                 {CountT, ListsT} -> {CountT, 0, 0, ListsT};
                                 {CountT, MaxIdT, MaxNumT, ListsT} -> {CountT, MaxIdT, MaxNumT, ListsT}
                             end,
            NewCount = Count + 1,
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
            NewMaxId = util:if_true(NextId > MaxId, NextId, MaxId),
            NewMaxNum = util:if_true(NewMaxId =:= MaxId, MaxNum, 0),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewMaxId, NewMaxNum, NewList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole2, Bid),
            holiday_lib:push_holiday_one(NewRole2, Bid),
            case MaxId == 0 of
                true -> %% 假如原层数ID是0，则直接以上一层数据上榜
                    rank_listener:handle(adventure_holiday, NewRole2, #{count => max(NextId - 1, 1), num => 21});
                _ ->
                    skip
            end,
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, end_time = EndTime, bid = Bid, tbid = ?hd_7005_rank_adventure},
        Role = #role{m_adventure = #m_adventure{id = Id, explore_num = ExploreNum}}, #evt_adventure_explore{}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, MaxId, MaxNum, Lists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                                                {CountT, ListsT} -> {CountT, Id, ExploreNum, ListsT};
                                                {CountT, 0, 0, ListsT} -> {CountT, Id, ExploreNum, ListsT};
                                                {CountT, MaxIdT, MaxNumT, ListsT} -> {CountT, MaxIdT, MaxNumT, ListsT}
                                            end,
            NewMaxNum = util:if_true(MaxId =:= Id andalso ExploreNum > MaxNum, ExploreNum, MaxNum),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {Count, MaxId, NewMaxNum, Lists}, ExpireSec),
            case Id >= MaxId of
                true ->  %% 不用每次都做上榜处理
                    rank_listener:handle(adventure_holiday, NewRole2, #{count => MaxId, num => NewMaxNum});
                _ ->
                    skip
            end,
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, end_time = EndTime, bid = Bid, tbid = ?hd_7009_rank_secret_dun, reward = [Reward, _]}, Role, #evt_planes_kill_guard{}) ->
    Now = date:unixtime(),
    case EndTime >= Now + ?day_s of
        true ->
            {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewCount = Count + 1,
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
            NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole2, Bid),
            holiday_lib:push_holiday_one(NewRole2, Bid),
            rank_listener:handle(secret_dun, NewRole2, #{time => Now, count => NewCount}),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
fire(Holiday, Role, _Evt) ->
    ?ERR("角色[~ts]处理活动~w失败:~w", [Role#role.name, Holiday, _Evt]),
    {ok, Role}.

%% @doc 查询活动数据
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [Reward, _], cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid =:= ?hd_7001_func_coin orelse TBid =:= ?hd_7002_rank_fast_combat orelse TBid =:= ?hd_7003_rank_shipping orelse TBid =:= ?hd_7004_rank_expedition
    orelse TBid =:= ?hd_7005_rank_adventure orelse TBid =:= ?hd_7009_rank_secret_dun ->
    Now = date:unixtime(),
    {Count, Lists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                         {CountT, ListsT} -> {CountT, ListsT};
                         {CountT, _, ListsT} -> {CountT, ListsT};    %% 兼容远征显示
                         {CountT, _, _, ListsT} -> {CountT, ListsT}  %% 兼容冒险显示
                     end,
    Fun =
        fun({Aim, NeedCount, Award, BStr}) ->
            Status = list_util:keyfind(Aim, Lists, 0),
            AimArgs = [
                {?holiday_ext_target, NeedCount, <<>>}
                ,{?holiday_ext_target_val, Count, <<>>}
            ],
            {Aim, BStr, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), Count, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_7006_func_boss, camp_id = CampId, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    Args = [{?holiday_int_args_camp_id, CampId, <<>>}],
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], Args, <<>>, []};
qry(#holiday{tbid = ?hd_7007_func_boss_new, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [], <<>>, []};
qry(#holiday{tbid = ?hd_7010_nian, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [], <<>>, []};
qry(#holiday{bid = Bid, tbid = TBid}, Role) ->
    ?ERR("[~ts]查询未处理的活动[Bid:~w:~w]", [Role#role.name, Bid, TBid]),
    {error, not_found}.

%% @doc 领取奖励
-spec take(#holiday{}, #role{}, pos_integer(), pos_integer()) -> {error, bitstring()} | {ok, bitstring(), #role{}}.
take(Holiday = #holiday{tbid = ?hd_7004_rank_expedition, camp_id = CampId, bid = Bid, reward = [Reward, _]}, Role, Aim, _Arg) ->
    {Count, RankCount, Lists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                         {CountT, ListsT} -> {CountT, CountT, ListsT};
                         {CountT, RankCountT, ListsT} -> {CountT, RankCountT, ListsT}
                     end,
    Status = list_util:keyfind(Aim, Lists, ?holiday_status_not),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_after ->
            {error, ?T("该奖励已领取")};
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_not ->
            {error, ?T("奖励未激活")};
        {Aim, _NeedCount, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_func_coin),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_远征精英"), util:fbin("远征精英领取奖励:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {Count, RankCount, NewList}, ExpireSec),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_7005_rank_adventure, camp_id = CampId, bid = Bid, reward = [Reward, _]}, Role, Aim, _Arg) ->
    {Count, MaxId, MaxNum, Lists} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                                    {CountT, ListsT} -> {CountT, 0, 0, ListsT};
                                    {CountT, MaxIdT, MaxNumT, ListsT} -> {CountT, MaxIdT, MaxNumT, ListsT}
                                end,
    Status = list_util:keyfind(Aim, Lists, ?holiday_status_not),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_after ->
            {error, ?T("该奖励已领取")};
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_not ->
            {error, ?T("奖励未激活")};
        {Aim, _NeedCount, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_func_coin),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_冒险集结"), util:fbin("冒险集结领取奖励:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {Count, MaxId, MaxNum, NewList}, ExpireSec),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_7009_rank_secret_dun, camp_id = CampId, bid = Bid, reward = [Reward, _]}, Role, Aim, _Arg) ->
    {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Status = list_util:keyfind(Aim, Lists, ?holiday_status_not),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_after ->
            {error, ?T("该奖励已领取")};
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_not ->
            {error, ?T("奖励未激活")};
        {Aim, _NeedCount, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_rank_secret_dun),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_位面谜踪"), util:fbin("位面谜踪领取奖励:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {Count, NewList}, ExpireSec),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(Holiday = #holiday{tbid = TBid, camp_id = CampId, bid = Bid, reward = [Reward, _]}, Role, Aim, _Arg)
    when TBid =:= ?hd_7001_func_coin orelse TBid =:= ?hd_7002_rank_fast_combat orelse TBid =:= ?hd_7003_rank_shipping ->
    {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Status = list_util:keyfind(Aim, Lists, ?holiday_status_not),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_after ->
            {error, ?T("该奖励已领取")};
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_not ->
            {error, ?T("奖励未激活")};
        {Aim, _NeedCount, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_func_coin),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    case TBid of
                        ?hd_7001_func_coin -> log:log_gain(Gain, Role, NRole, ?LS("运营活动_点石成金"), util:fbin("点金活动领取奖励:~w", [Aim]));
                        ?hd_7002_rank_fast_combat -> log:log_gain(Gain, Role, NRole, ?LS("运营活动_速战达人"), util:fbin("速战达人领取奖励:~w", [Aim]));
                        ?hd_7003_rank_shipping -> log:log_gain(Gain, Role, NRole, ?LS("运营活动_远航夺宝"), util:fbin("远航夺宝领取奖励:~w", [Aim]))
                    end,
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {Count, NewList}, ExpireSec),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(#holiday{bid = Bid}, Role, Aim, Arg) ->
    ?ERR("[~ts]无法领取奖励[Bid:~w][Aim:~w][Arg:~w]", [Role#role.name, Bid, Aim, Arg]),
    {error, <<>>}.

%% 2020.02.18位面改版活动处理
handle_hd_7009_2020_02_18(Holiday = #holiday{camp_id = CampId, tbid = TBid, start_time = StartTime, end_time = EndTime}) ->
    Sid = sys_lib:srv_id(),
    NoSids = [<<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>],
    case TBid =:= ?hd_7009_rank_secret_dun andalso (not lists:member(Sid, NoSids)) andalso StartTime < 1582164000 of
        true ->
            case sys_env:get(hd_7009_2020_02_18) of
                {_, _} ->
                    skip;
                _ ->
                    Sid = sys_lib:srv_id(),
                    sys_env:save(hd_7009_2020_02_18, {CampId, Sid}),
                    case EndTime - date:unixtime() > ?day_s of
                        true ->
                            do_reward(Holiday, #{flag => reward}),
                            util:set_timer({rank_clear, CampId}, 60, {apply, {?MODULE, clear_rank, [?rank_secret_dun]}});
                        _ ->
                            skip
                    end
            end;
        _ ->
            skip
    end.

%% @doc 排行榜活动初始化
-spec init(#holiday{}) -> ok.
init(Holiday = #holiday{camp_id = CampId, tbid = TBid}) ->
    Now = date:unixtime(),
    {NextTime, MFA} = init_timer(Holiday, Now),
    ?DEBUG("时间:~w", [{CampId, TBid, NextTime}]),
    case  NextTime > 0 andalso NextTime < 86400 * 30 of
        true when TBid =/= ?hd_7004_rank_expedition ->
            handle_hd_7009_2020_02_18(Holiday),
            util:set_timer({rank, CampId}, NextTime, {apply, MFA});
        _ ->
            Sid = sys_lib:srv_id(),
            NoSids = [<<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>, <<"symlf_301">>,<<"symlf_303">>,<<"symlf_307">>,<<"symlf_308">>,<<"symlf_310">>,<<"symlf_314">>,<<"symlf_321">>,<<"symlf_324">>,<<"symlf_333">>,<<"symlf_336">>,<<"symlf_340">>,<<"symlf_342">>,<<"symlf_343">>,<<"symlf_349">>,<<"symlf_352">>,<<"symlf_355">>,<<"symlf_360">>,<<"symlf_364">>,<<"symlf_365">>,<<"symlf_370">>,<<"symlf_377">>,<<"symlf_379">>,<<"symlf_380">>,<<"symlf_381">>,<<"symlf_386">>,<<"symlf_387">>,<<"symlf_391">>,<<"symlf_392">>,<<"symlf_393">>,<<"symlf_394">>,<<"symlf_395">>,<<"symlf_396">>,<<"symlf_397">>],
            case TBid =:= ?hd_7004_rank_expedition andalso (not lists:member(Sid, NoSids)) of
                true ->
                    util:unset_timer({rank,CampId}),
                    case sys_env:get(hd_7004_2019_12_17) of
                        {_, _} ->
                            skip;
                        _ ->
                            sys_env:save(hd_7004_2019_12_17, {CampId, Sid}),
                            do_reward(Holiday, #{flag => reward})
                    end;
                _ ->
                    skip
            end
    end,
    ok.

%% @doc 初始化定时器
init_timer(#holiday{end_time = EndTime, bid = Bid, tbid = TBid, camp_id = CampId}, Now)
    when TBid =:= ?hd_7001_func_coin orelse TBid =:= ?hd_7002_rank_fast_combat orelse TBid =:= ?hd_7003_rank_shipping orelse TBid =:= ?hd_7004_rank_expedition
    orelse TBid =:= ?hd_7005_rank_adventure orelse TBid =:= ?hd_7009_rank_secret_dun ->
    NextTime = EndTime - Now - ?day_s + 2,  %% 加2秒  配置的结束时间点是59分59秒  有玩家卡点抢榜成功 排行奖励是59秒时候的数据 lfl 2019.7.11
    RankType = case TBid of
                   ?hd_7001_func_coin -> ?rank_holiday_coin_rank;
                   ?hd_7002_rank_fast_combat -> ?rank_holiday_fast_combat_rank;
                   ?hd_7003_rank_shipping -> ?rank_holiday_shipping_rank;
                   ?hd_7004_rank_expedition -> ?rank_holiday_expedition_rank;
                   ?hd_7009_rank_secret_dun -> ?rank_secret_dun;
                   _ -> ?rank_holiday_adventure_rank
               end,
    util:set_timer({rank_clear, CampId}, EndTime - Now, {apply, {?MODULE, clear_rank, [RankType]}}),
    {NextTime, {?MODULE, apply_reward, [Bid, #{flag => reward}]}};
init_timer(#holiday{camp_id = CampId, end_time = EndTime, tbid = TBid, bid = Bid}, Now) when TBid =:= ?hd_7006_func_boss  ->
    RankType = ?rank_holiday_boss,
    NextTime = EndTime - Now, %% 加2秒  配置的结束时间点是59分59秒  有玩家卡点抢榜成功 排行奖励是59秒时候的数据 lfl 2019.7.11
    util:set_timer({rank_clear, CampId}, NextTime, {apply, {?MODULE, clear_rank, [RankType]}}),
    {NextTime, {?MODULE, apply_reward, [Bid, #{flag => reward}]}};

init_timer(#holiday{end_time = EndTime, bid = Bid}, Now) ->
    NextTime = EndTime - Now,
    {NextTime, {?MODULE, apply_reward, [Bid, #{flag => reward}]}}.

%% @doc 奖励发放处理
-spec apply_reward(integer(), map()) -> ok.
apply_reward(Bid, Args) ->
    Flag = maps:get(flag, Args, notice),
    case holiday_lib:get_holiday(Bid) of
        Holiday = #holiday{camp_id = CampId} when Flag =:= reward ->
            case check_do(CampId) of
                true ->
                    ?INFO("活动id:~w, 活动bid:~w, 执行排行结算", [CampId, Bid]),
                    do_reward(Holiday, Args);
                _ ->
                    ?INFO("活动id:~w, 活动bid:~w, 执行排行结算判断失败, 已执行过排行结算", [CampId, Bid]),
                    ok
            end;
        #holiday{} -> ok;
        _ ->
            ?ERR("活动~w已不存在:~w", [Bid, Args])
    end.

check_do(CampId) when CampId == 46058 orelse CampId == 44009 ->
    case get(holiday_rank_bug_camp_id) of
        L = [_ | _] ->
            case lists:member(46058, L) orelse lists:member(44009, L) of
                true -> false;
                _ ->
                    put(holiday_rank_bug_camp_id, [CampId | L]),
                    true
            end;
        _ ->
            put(holiday_rank_bug_camp_id, [CampId]),
            true
    end;
check_do(_CampId) ->
    true.

do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7001_func_coin, reward = [_, RankAwardsT]}, _Args) ->
    RankAwards = lists:keysort(1, RankAwardsT),
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_coin_rank),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case [{LimitRank, AwardT} || {_, LimitRank, AwardT}<- RankAwards, Rank =< LimitRank] of
            [{_, Award} | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("恭喜您在点石成金活动中获得了第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("点石成金活动排行奖励"), Content, MailAssets, MailItems,  ?T("点石成金活动排行奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
    end,
    lists:map(Fun, L),
    %% 2天后清空排行榜
%%    util:set_timer({rank, CampId}, ?day_s(2), {apply, {?MODULE, clear_rank, [?rank_holiday_coin_rank]}}),
    ok;
do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7002_rank_fast_combat, reward = [_, RankAwardsT]}, _Args) ->
    RankAwards = lists:keysort(1, RankAwardsT),
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_fast_combat_rank),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case [{LimitRank, AwardT} || {_, LimitRank, AwardT}<- RankAwards, Rank =< LimitRank] of
            [{_, Award} | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("恭喜您在速战达人活动中获得了第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("速战达人活动排行奖励"), Content, MailAssets, MailItems,  ?T("速战达人活动排行奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    %% 2天后清空排行榜
%%    util:set_timer({rank, CampId}, ?day_s(2), {apply, {?MODULE, clear_rank, [?rank_holiday_fast_combat_rank]}}),
    ok;
do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7003_rank_shipping, reward = [_, RankAwardsT]}, _Args) ->
    RankAwards = lists:keysort(1, RankAwardsT),
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_shipping_rank),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case [{LimitRank, AwardT} || {_, LimitRank, AwardT}<- RankAwards, Rank =< LimitRank] of
            [{_, Award} | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("恭喜您在远航夺宝活动中获得了第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("远航夺宝活动排行奖励"), Content, MailAssets, MailItems,  ?T("远航夺宝活动排行奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    %% 2天后清空排行榜
%%    util:set_timer({rank, CampId}, ?day_s(2), {apply, {?MODULE, clear_rank, [?rank_holiday_shipping_rank]}}),
    ok;
do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7004_rank_expedition, reward = [_, RankAwardsT]}, _Args) ->
    RankAwards = lists:keysort(1, RankAwardsT),
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_expedition_rank),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case [{LimitRank, AwardT} || {_, LimitRank, AwardT}<- RankAwards, Rank =< LimitRank] of
            [{_, Award} | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("恭喜您在远征精英活动中获得了第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("远征精英活动排行奖励"), Content, MailAssets, MailItems,  ?T("远征精英活动排行奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    %% 2天后清空排行榜
%%    util:set_timer({rank, CampId}, ?day_s(2), {apply, {?MODULE, clear_rank, [?rank_holiday_expedition_rank]}}),
    ok;
do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7005_rank_adventure, reward = [_, RankAwardsT]}, _Args) ->
    RankAwards = lists:keysort(1, RankAwardsT),
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_adventure_rank),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case [{LimitRank, AwardT} || {_, LimitRank, AwardT}<- RankAwards, Rank =< LimitRank] of
            [{_, Award} | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("恭喜您在冒险集结活动中获得了第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("冒险集结活动排行奖励"), Content, MailAssets, MailItems,  ?T("冒险集结活动排行奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    ok;
do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7006_func_boss}, _Args) ->
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_boss),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case holiday_boss_data:rank_reward(Rank) of
            Award = [_ | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("亲爱的冒险者大人，恭喜您在星空试炼中获取了第~ts名的成绩，附件是您的奖励。请注意查收"), [{red, Rank}]),
                Mail = {?T("星空试炼奖励"), Content, MailAssets, MailItems,  ?T("星空试炼奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    ok;
do_reward(#holiday{camp_id = _CampId, tbid = ?hd_7009_rank_secret_dun, reward = [_, RankAwardsT]}, _Args) ->
    RankAwards = lists:keysort(1, RankAwardsT),
    #rank{list = L} = rank_mgr:lookup(?rank_secret_dun),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case [{LimitRank, AwardT} || {_, LimitRank, AwardT}<- RankAwards, Rank =< LimitRank] of
            [{_, Award} | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("亲爱的冒险者大人：\n恭喜您在位面谜踪活动中获得了第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("位面谜踪活动排行奖励"), Content, MailAssets, MailItems,  ?T("位面谜踪活动排行奖励")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
          end,
    lists:map(Fun, L),
    %% 2天后清空排行榜
%%    util:set_timer({rank, CampId}, ?day_s(2), {apply, {?MODULE, clear_rank, [?rank_holiday_expedition_rank]}}),
    ok;
do_reward(#holiday{bid = Bid}, Args) ->
    ?ERR("活动[~w]查找不到处理方法[Args:~w]", [Bid, Args]).

%% @doc 清排行榜
-spec clear_rank(db|data) -> ok.
clear_rank(db) ->  %% 后台活动
    rank_mgr:clear([]);
clear_rank(data) -> %% 配置表
    rank_mgr:clear([]);
clear_rank(Type) -> %% 清指定排行榜
    log_rank:save(Type),
    rank_mgr:clear([Type]).

%% @doc 打包排行榜数据
-spec pack(MyId::tuple(), integer(), integer()) -> tuple().
pack(MyId, RType, Len) ->
    #rank{list = L} = rank_mgr:lookup(RType),
    L1 = lists:sublist(L, Len),
    CliL = [{Rid, SrvId, Name, Sex, LookId, Lev, Val} || #rank_rc{id = {Rid, SrvId}, name = Name, look_id = LookId, sex = Sex, lev = Lev, val1 = Val} <- L1],
    case lists:keyfind(MyId, ?rank_rc_key, L) of
        #rank_rc{idx = Idx} -> {Idx, CliL};
        _ -> {0, CliL}
    end.

%% @doc 活动类型转换成排行榜类型
-spec rank_type(integer()) -> integer().
rank_type(_Bid) ->
    ?ERR("查找不到指定排行榜类型:~w", [_Bid]),
    0.

%% @doc 检查第一名
%% check_first_cond(_RType, _Rc) -> true.

%% 整理出哪些角色要发什么奖励
%% send_rank_reward_1([], _RoleList, _LastIndex, Result) ->
%%     Result;
%% send_rank_reward_1(_Rewards, [], _LastIndex, Result) ->
%%     Result;
%% send_rank_reward_1([{Index, ItemList, _AimStr} | TReward], RoleList, LastIndex, Result) ->
%%     {RoleList1, TRL} = list_util:split(Index - LastIndex, RoleList),
%%     send_rank_reward_1(TReward, TRL, Index, [{Index, RoleList1, ItemList}|Result]);
%% send_rank_reward_1([{Index, LeaderItems, ItemList, _AimStr} | TReward], RoleList, LastIndex, Result) ->
%%     {RoleList1, TRL} = list_util:split(Index - LastIndex, RoleList),
%%     send_rank_reward_1(TReward, TRL, Index, [{Index, RoleList1, LeaderItems, ItemList}|Result]).

%% @doc 获取点金活动奖励数据
-spec get_rank_award(#role{}, pos_integer()) -> {pos_integer(), list()}.
get_rank_award(#role{id = Id}, Bid) ->
    TBid = holiday_lib:get_tbid(Bid),
    RankType = case TBid of
                   ?hd_7001_func_coin -> ?rank_holiday_coin_rank;
                   ?hd_7002_rank_fast_combat -> ?rank_holiday_fast_combat_rank;
                   ?hd_7003_rank_shipping -> ?rank_holiday_shipping_rank;
                   ?hd_7004_rank_expedition -> ?rank_holiday_expedition_rank;
                   ?hd_7009_rank_secret_dun -> ?rank_secret_dun;
                   _ -> ?rank_holiday_adventure_rank
               end,
    {MyRank, _} = pack(Id, RankType, 1),
    case holiday_lib:get_holiday(Bid) of
        #holiday{reward = [_, Awards]} ->
            {MyRank, Awards};
        _ ->
            {MyRank, []}
    end.