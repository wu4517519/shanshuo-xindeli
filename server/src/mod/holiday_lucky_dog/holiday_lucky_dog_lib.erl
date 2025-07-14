%%----------------------------------------------------
%% 
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lucky_dog_lib).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,info/1
    ,award/2
    ,fire/3
    ,apply_calc_num/2
    ,push_point/1
    ,click_ico/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_lucky_dog.hrl").
-include("gain.hrl").
-include("var.hrl").

%% @doc 初始化
init() -> #m_holiday_lucky_dog{}.

%% @doc 登录
login(Role = #role{m_holiday_lucky_dog = M = #m_holiday_lucky_dog{ext = Ext, camp_id = CampId, info = Info}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId} -> %% 相同活动
            push_point(Role),
            {ok, Role};
        #holiday{camp_id = NewCampId} -> %% 开启了新活动
            %% 1.补发上期任务奖励
            Role1 = do_award(Role, Info),
            %% 2.初始化新的活动数据
            NewExt = lists:keydelete(old_data, 1, Ext),
            NewInfo = do_init_info(NewCampId),
            M1 = M#m_holiday_lucky_dog{camp_id = NewCampId, info = NewInfo, ext = [{old_data, M} | NewExt]},
            NewRole = Role1#role{m_holiday_lucky_dog = M1},
            push_point(NewRole),
            {ok, NewRole};
        _ when CampId == 0 -> %% 活动已结算过
            {ok, Role};
        _ -> %% 活动已结束
            %% 1.补发上期任务奖励
            Role1 = do_award(Role, Info),
            %% 2.初始化新的活动数据
            NewExt = lists:keydelete(old_data, 1, Ext),
            M1 = M#m_holiday_lucky_dog{camp_id = 0, info = [], ext = [{old_data, M} | NewExt]},
            {ok, Role1#role{m_holiday_lucky_dog = M1}}
    end.

%% @doc 0点更新
zero_flush(Role = #role{m_holiday_lucky_dog = M = #m_holiday_lucky_dog{ext = Ext, camp_id = CampId, info = Info}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of %% 数据初始化的时候 还是不加角色判断 只要本服开了就初始化一份
        #holiday{camp_id = CampId} -> %% 相同活动
            push_point(Role),
            {ok, Role};
        #holiday{camp_id = NewCampId} -> %% 开启了新活动
            %% 1.补发上期任务奖励
            Role1 = do_award(Role, Info),
            %% 2.初始化新的活动数据
            NewExt = lists:keydelete(old_data, 1, Ext),
            NewInfo = do_init_info(NewCampId),
            M1 = M#m_holiday_lucky_dog{camp_id = NewCampId, info = NewInfo, ext = [{old_data, M} | NewExt]},
            NewRole = Role1#role{m_holiday_lucky_dog = M1},
            push_point(NewRole),
            {ok, NewRole};
        _ when CampId == 0 -> %% 活动已结算过
            {ok, Role};
        _ -> %% 活动已结束
            %% 1.补发上期任务奖励
            Role1 = do_award(Role, Info),
            %% 2.初始化新的活动数据
            NewExt = lists:keydelete(old_data, 1, Ext),
            M1 = M#m_holiday_lucky_dog{camp_id = 0, info = [], ext = [{old_data, M} | NewExt]},
            {ok, Role1#role{m_holiday_lucky_dog = M1}}
    end.

do_init_info(CampId) ->
    Periods = holiday_lucky_dog_data:get_period(CampId),
    [to_quest(Period, Ids) || {Period, Ids} <- Periods].
to_quest(Period, Ids) ->
    {Period, to_quest(Ids)}.
to_quest(Ids) when is_list(Ids) ->
    [to_quest(Id) || Id <- Ids];
to_quest(Id) -> #holiday_lucky_dog_quest{quest_id = Id}.

%% @doc 补发奖励
do_award(Role = #role{m_holiday_lucky_dog = #m_holiday_lucky_dog{camp_id = CampId}}, Info) ->
    Fun = fun({Period, Quests}, Acc) ->
        Fun2 = fun(#holiday_lucky_dog_quest{finish = Finish, lucky_type = LuckyType}, Acc2) ->
            case Finish of
                1 ->
                    Award = holiday_lucky_dog_data:get_quest_award({CampId, Period, LuckyType}),
                    item_lib:merge(Award, Acc2);
                _ ->
                    Acc2
            end
        end,
        lists:foldl(Fun2, Acc, Quests)
    end,
    case lists:foldl(Fun, [], Info) of
        AllAward = [_|_] ->
            {Assets, Items} = format:split_assets_items(AllAward),
            {ok, NewRole} = mail:add(Role, {?T("新春锦鲤活动奖励补发"), ?T("亲爱的冒险者大人，这是您未领取的新春锦鲤活动奖励，请查收！"), Assets, Items, ?LS("~新春锦鲤活动奖励补发")}),
            NewRole;
        _ ->
            Role
    end.

%% @doc 请求基础数据
-spec info(#role{}) -> ok.
info(Role = #role{m_holiday_lucky_dog = #m_holiday_lucky_dog{info = L}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId, start_time = StartTime, end_time = EndTime} ->
            Now = date:unixtime(),
            Period = date:day_diff(StartTime, Now) + 1,
            {_, Status, _} = holiday_lucky_dog_mgr:get_info(CampId),
            Fun = fun({PeriodT, Quests}, Acc) ->
                StatusT = case PeriodT > Period orelse (PeriodT == Period andalso Status == ?false) of
                              true -> ?false;
                              _ -> ?true
                          end,
                Fun2 = fun(Q = #holiday_lucky_dog_quest{quest_id = QuestId, lucky_type = LuckyType, val = Val, finish = Finish}, Acc2) ->
                    NewFinish =
                    case Finish of
                        0 ->
                            case holiday_lucky_dog_data:get_quest(QuestId) of
                                {_, _, TagVal, _} when is_integer(TagVal) andalso Val >= TagVal -> 1;
                                _ -> 0
                            end;
                        _ -> Finish
                    end,
                    PushFinish = util:if_true(StatusT == ?true, NewFinish, 0),
                    PushLuckyType = util:if_true(StatusT == ?true, LuckyType, 0),
                    [Q#holiday_lucky_dog_quest{finish = PushFinish, lucky_type = PushLuckyType} | Acc2]
                end,
                PushQuests = lists:foldl(Fun2, [], Quests),
                [{PeriodT, StatusT, PushQuests} | Acc]
            end,
            PushList = lists:foldl(Fun, [], L),
            sys_conn:pack_send(28400, {Period, StartTime, EndTime, PushList});
        _ ->
            sys_conn:pack_send(28400, {0, 0, 0, []})
    end,
    ok.

%% @doc 领取奖励
-spec award(#role{}, Period :: pos_integer()) -> ok.
award(Role = #role{m_holiday_lucky_dog = #m_holiday_lucky_dog{info = Info}}, Period) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId, start_time = StartTime} ->
            Now = date:unixtime(),
            NowPeriod = date:day_diff(StartTime, Now) + 1,
            {_, Status, _} = holiday_lucky_dog_mgr:get_info(CampId),
            case Period < NowPeriod orelse (Period == NowPeriod andalso Status == ?true) of
                true ->
                    case lists:keyfind(Period, 1, Info) of
                        {_, Quests} ->
                            Fun2 = fun(Q = #holiday_lucky_dog_quest{finish = Finish, lucky_type = LuckyType}, {Acc1, Acc2}) ->
                                case Finish of
                                    1 ->
                                        Award = holiday_lucky_dog_data:get_quest_award({CampId, Period, LuckyType}),
                                        {[Q#holiday_lucky_dog_quest{finish = 2} | Acc1], item_lib:merge(Award, Acc2)};
                                    _ ->
                                        {[Q | Acc1], Acc2}
                                end
                            end,
                            case lists:foldl(Fun2, {[], []}, Quests) of
                                {NewQuests, Award = [_ | _]} ->
                                    GL = format:val_to_gain(Award, holiday_lucky_dog_award),
                                    case role_gain:do_notice(Role, GL) of
                                        {ok, NewRole = #role{m_holiday_lucky_dog = M = #m_holiday_lucky_dog{info = NewInfo}}} ->
                                            log:log_gain(GL, Role, NewRole, util:fbin(?LS("运营活动_幸运锦鲤"), []), util:fbin(?LS("周期:~w, 获得:~w"), [Period, Award])),
                                            NewM = M#m_holiday_lucky_dog{info = lists:keystore(Period, 1, NewInfo, {Period, NewQuests})},
                                            NewRole2 = NewRole#role{m_holiday_lucky_dog = NewM},
                                            info(NewRole2),
                                            {ok, NewRole2};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        _ ->
                                            {false, ?T("领取出错")}
                                    end;
                                _ ->
                                    {false, ?T("没有可领取的奖励")}
                            end;
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    {false, ?T("没有可领取的奖励!")}
            end;
        _ ->
            {false, ?T("活动已结束")}
    end.

%% @doc 触发事件
fire(Role = #role{m_holiday_lucky_dog = M = #m_holiday_lucky_dog{info = Info}}, Type, AddRmd) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId, start_time = StartTime} when  Type == evt_cli_loaded orelse Type == evt_high_recruit orelse Type == evt_arena_fight_result
            orelse Type == charge_rmb orelse Type == evt_dial orelse Type == evt_dungeon_stone_fight orelse Type == evt_friend_present
            orelse Type == evt_dungeon_fast_combat orelse Type == evt_share_game ->
            Now = date:unixtime(),
            Period = date:day_diff(StartTime, Now) + 1,
            {_, Status, _} = holiday_lucky_dog_mgr:get_info(CampId),
            case lists:keyfind(Period, 1, Info) of
                {_, Quests} when Status == 0 ->
                    Fun = fun(Q = #holiday_lucky_dog_quest{quest_id = QuestId, finish = Finish}, Acc) ->
                        case Finish == 0 of
                            true ->
                                case holiday_lucky_dog_data:get_quest(QuestId) of
                                    {evt_cli_loaded,_, Need,_} when Type == evt_cli_loaded ->
                                        NewQ = do_add_val(Role, Q, Period, Need, 1),
                                        [NewQ | Acc];
                                    {evt_high_recruit,_, Need,_} when Type == evt_high_recruit ->
                                        NewQ = do_add_val(Role, Q, Period, Need, AddRmd),
                                        [NewQ | Acc];
                                    {evt_arena_fight_result,_, Need,_} when Type == evt_arena_fight_result ->
                                        NewQ = do_add_val(Role, Q, Period, Need, 1),
                                        [NewQ | Acc];
                                    {charge_rmb, _, Need, _} when  Type == charge_rmb ->
                                        NewQ = do_add_val(Role, Q, Period, Need, trunc(AddRmd)),
                                        [NewQ | Acc];
                                    {evt_dial,_, Need,_} when Type == evt_dial ->
                                        NewQ = do_add_val(Role, Q, Period, Need, AddRmd),
                                        [NewQ | Acc];
                                    {evt_dungeon_stone_fight,_, Need,_} when Type == evt_dungeon_stone_fight ->
                                        NewQ = do_add_val(Role, Q, Period, Need, 1),
                                        [NewQ | Acc];
                                    {evt_friend_present,_, Need,_} when Type == evt_friend_present ->
                                        NewQ = do_add_val(Role, Q, Period, Need, 1),
                                        [NewQ | Acc];
                                    {evt_dungeon_fast_combat,_, Need,_} when Type == evt_dungeon_fast_combat ->
                                        NewQ = do_add_val(Role, Q, Period, Need, 1),
                                        [NewQ | Acc];
                                    {evt_share_game,_, Need,_} when Type == evt_share_game ->
                                        NewQ = do_add_val(Role, Q, Period, Need, 1),
                                        [NewQ | Acc];
                                    _ ->
                                        [Q | Acc]
                                end;
                            _ -> [Q | Acc]
                        end;
                        (Temp, Acc) -> [Temp | Acc]
                    end,
                    NewQuests = lists:foldl(Fun, [], Quests),
                    NewRole = Role#role{m_holiday_lucky_dog = M#m_holiday_lucky_dog{info = lists:keystore(Period, 1, Info, {Period, NewQuests})}},
                    info(NewRole),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

do_add_val(Role = #role{id = RoleId, lev = Lev}, Q = #holiday_lucky_dog_quest{quest_id = QuestId, val = Val}, Period, Need, AddVal) ->
    NewVal = AddVal + Val,
    AccRmb = charge_misc:charge_sum(Role),
    case NewVal >= Need of
        true -> %% 异步处理，预防call堵塞
            holiday_lucky_dog_mgr:info({calc_num, RoleId, Period, QuestId, Lev, AccRmb});
        _ ->
            skip
    end,
    Q#holiday_lucky_dog_quest{val = NewVal}.

apply_calc_num(Role = #role{m_holiday_lucky_dog = M = #m_holiday_lucky_dog{info = Info}}, {calc_num, Period, QuestId, Num, LuckyType}) ->
    case lists:keyfind(Period, 1, Info) of
        {_, Quests} ->
            case lists:keyfind(QuestId, #holiday_lucky_dog_quest.quest_id, Quests) of
                Q = #holiday_lucky_dog_quest{finish = 0} ->
                    NewQ = Q#holiday_lucky_dog_quest{num = Num, lucky_type = LuckyType, finish = 1},
                    NewQuests = lists:keystore(QuestId, #holiday_lucky_dog_quest.quest_id, Quests, NewQ),
                    NewInfo = lists:keystore(Period, 1, Info, {Period, NewQuests}),
                    NewM = M#m_holiday_lucky_dog{info = NewInfo},
                    NewRole = Role#role{m_holiday_lucky_dog = NewM},
                    log:save(holiday_lucky_dog_info, {NewRole, util:fbin(?LS("号码：~w，任务Id:~w，大奖名次：~w"), [Num, QuestId, LuckyType])}),
                    info(NewRole),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        _ -> {ok, Role}
    end.

%% @doc 请求红点
-spec push_point(#role{}) -> ok.
push_point(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{} ->
            case var:get_var(Role, day, ?var_day_lucky_dog_point, ?false) of   %% 活动期间每天首次登录有红点
                ?false ->
                    sys_conn:pack_send(28402, {?true, <<>>});
                _ ->
                    sys_conn:pack_send(28402, {?false, <<>>})
            end;
        _ ->
            sys_conn:pack_send(28402, {?false, ?T("活动未开启")})
    end.

%% @doc 点击图标
-spec click_ico(#role{}) -> {ok, #role{}} | {false, binary()}.
click_ico(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{} ->
            case var:get_var(Role, day, ?var_day_lucky_dog_point, ?false) of   %% 活动期间首次登录有红点
                ?false ->
                    NRole1 = var:set_var(Role, day, ?var_day_lucky_dog_point, ?true),
                    push_point(NRole1),
                    {ok, NRole1};
                _ ->
                    {false, ?T("红点已消失")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.
