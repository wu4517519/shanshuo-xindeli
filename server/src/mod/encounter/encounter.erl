%%----------------------------------------------------
%% 奇遇冒险
%%
%% @author linguohui
%%----------------------------------------------------
-module(encounter).
-export([
     init/0
    ,push/1
    ,push/2
    ,answer/1
    ,login/1
    ,level_up/2
    ,judge/2
    ,update_question/1
    ,page/3
    ,power_up/2
    ,choice/2
]).
-include("common.hrl").
-include("role.hrl").
-include("encounter.hrl").
-include("timer.hrl").
-include("partner.hrl").
-include("trigger.hrl").
-include("gain.hrl").

%% @doc 初始化
init() ->
    #m_encounter{}.

%% @doc 推送信息
-spec push(#role{}) -> ok.
push(#role{m_encounter = #m_encounter{id = Id, page = Page}}) ->
    role:pack_send(27100, {Id, Page}),
    ok;
push(_) ->
    ok.

%% @doc 推送信息
-spec push(#role{}, pos_integer()) -> ok.
push(#role{m_encounter = #m_encounter{had_list = HadList}}, Code = 27102) ->
    role:pack_send(Code, {HadList}),
    ok;
push(_, _) ->
    ok.

%% @doc 等级触发加定时器
-spec level_up(pos_integer(), #role{}) -> #role{}.
level_up(OldLev, Role = #role{lev = NewLev, m_encounter = Encounter = #m_encounter{id = 0}}) ->
    case [NeedId || {NeedLev, NeedId} <- encounter_data:get_lev_id(), NeedLev > OldLev, NeedLev =< NewLev] of
        [] ->
            LimitLev = ?encounter_lev,
            case OldLev < LimitLev andalso NewLev >= LimitLev of
                true ->
                    TimerRole = set_timer(Role),
                    TimerRole;
                _ ->
                    Role
            end;
        NeedIds ->
            NewId = lists:max(NeedIds),
            NewEncounter = Encounter#m_encounter{must_id = NewId},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole1} = update_question(NewRole),
            NewRole1
    end;
level_up(OldLev, Role = #role{lev = NewLev, m_encounter = Encounter}) ->
    case [NeedId || {NeedLev, NeedId} <- encounter_data:get_lev_id(), NeedLev > OldLev, NeedLev =< NewLev] of
        [] ->
            Role;
        NeedIds ->
            NewId = lists:max(NeedIds),
            NewEncounter = Encounter#m_encounter{must_id = NewId},
            NewRole = Role#role{m_encounter = NewEncounter},
            NewRole
    end.

%% @doc 战力刷新
-spec power_up(#r_evt_power{}, #role{}) -> {ok, #role{}}.
power_up(#r_evt_power{power = Power}, Role = #role{m_encounter = Encounter = #m_encounter{id = 0, max_power = MaxPower}}) when Power > MaxPower ->
    case [NeedId || {NeedPower, NeedId} <- encounter_data:get_power_id(), NeedPower > MaxPower, NeedPower =< Power] of
        [] ->
            NewEncounter = Encounter#m_encounter{max_power = Power},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole};
        NeedIds ->
            NewId = lists:max(NeedIds),
            NewEncounter = Encounter#m_encounter{must_id = NewId, max_power = Power},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole1} = update_question(NewRole),
            {ok, NewRole1}
    end;
power_up(#r_evt_power{power = Power}, Role = #role{m_encounter = Encounter = #m_encounter{max_power = MaxPower}}) when Power > MaxPower ->
    case [NeedId || {NeedPower, NeedId} <- encounter_data:get_power_id(), NeedPower > MaxPower, NeedPower =< Power] of
        [] ->
            NewEncounter = Encounter#m_encounter{max_power = Power},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole};
        NeedIds ->
            NewId = lists:max(NeedIds),
            NewEncounter = Encounter#m_encounter{must_id = NewId, max_power = Power},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole}
    end;
power_up(_, Role) ->
    {ok, Role}.


%% @doc 登录给玩家加刷新题目定时器
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{max_power = MaxPower, m_encounter = Encounter = #m_encounter{max_power = EncounterMaxPower}}) ->
    Role1 =
        case EncounterMaxPower =:= 0 of
            true ->
                NewEncounter = Encounter#m_encounter{max_power = MaxPower},
                Role#role{m_encounter = NewEncounter};
            _ ->
                Role
        end,
    {_Tid, Role2} = role_trigger:add(#trigger{label = r_evt_power, m = ?MODULE, f = power_up, a = []}, Role1),
    TimerRole = set_timer(Role2),
    {ok, TimerRole}.

%% @doc 答题选项
-spec answer(#role{}) -> {ok, #role{}} | {false, string()}.
answer(Role = #role{lev = Lev, m_encounter = Encounter = #m_encounter{id = Id, had_list = HadList, choice = Choice}}) ->
    NewChoice =
        case Choice of
            0 ->
                1;
            _ ->
                Choice
        end,
    case check_answer(NewChoice, Lev, Id, Role) of
        {ok, RewardList} ->
            GainList = format:val_to_gain(RewardList, encounter),
            case role_gain:do_notice(Role, GainList) of
                {ok, GainRole} ->
                    log:log_gain(GainList, Role, GainRole, ?LS("奇遇冒险"), ?LS("奇遇冒险答题奖励")),
                    NewEncounter =
                        case lists:member(Id, HadList) of
                            true ->
                                Encounter#m_encounter{id = 0, page = 0, last_id = Id, choice = 0};
                            _ ->
                                Encounter#m_encounter{id = 0, page = 0, last_id = Id, choice = 0, had_list = [Id | HadList]}
                        end,
                    EncounterRole = GainRole#role{m_encounter = NewEncounter},
                    TimerRole = set_timer(EncounterRole),
                    push(TimerRole),
                    {ok, TimerRole};
                _ ->
                    {false, ?T("获取奖励失败")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 刷新题目
-spec update_question(#role{}) -> {ok, #role{}}.
%%没有必刷的id
update_question(Role = #role{lev = Lev, max_power = MaxPower, partner_bag = #partner_bag{partner_had = PartnerHadList}, m_encounter = Encounter = #m_encounter{id = 0, last_id = LastId, must_id = 0}}) ->
    Now = date:unixtime(),
    case filtrate_question(PartnerHadList, LastId, Lev, MaxPower) of
        NewId when is_integer(NewId) ->
            NewEncounter = Encounter#m_encounter{id = NewId, update_time = Now},
            EncounterRole = Role#role{m_encounter = NewEncounter},
            push(EncounterRole),
            {ok, EncounterRole};
        _ ->
            NewEncounter = Encounter#m_encounter{update_time = Now},
            EncounterRole = Role#role{m_encounter = NewEncounter},
            TimerRole = set_timer(EncounterRole),
            {ok, TimerRole}
    end;
%%有必刷的id
update_question(Role = #role{m_encounter = Encounter = #m_encounter{id = 0, must_id = MustId}}) ->
    Now = date:unixtime(),
    NewEncounter = Encounter#m_encounter{id = MustId, update_time = Now, must_id = 0},
    EncounterRole = Role#role{m_encounter = NewEncounter},
    push(EncounterRole),
    {ok, EncounterRole};
update_question(Role) ->
    {ok, Role}.

%% @doc 查询是否拥有该id
-spec judge(pos_integer(), #role{}) -> {pos_integer(), pos_integer()}.
judge(BaseId, #role{m_encounter = #m_encounter{had_list = HadList}}) ->
    case [Id || {Id, DataBaseId, _, _, _, _} <- encounter_data:get_question(), DataBaseId =:= BaseId, lists:member(Id, HadList)] of
        [] ->
            {?false, []};
        HadIdList ->
            {?true, HadIdList}
    end.

%% @doc 奇遇翻页
-spec page(pos_integer(), pos_integer(), #role{}) -> {ok, #role{}} | false.
page(Id, Page, Role = #role{m_encounter = Encounter = #m_encounter{id = EncounterId, page = EncounterPage}}) when Id > 0 andalso is_integer(Page)->
    case Id =:= EncounterId of
        true when Page > EncounterPage ->
            NewEncounter = Encounter#m_encounter{page = Page},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole};
        _ ->
            false
    end;
page(_, _, _) ->
    false.

%% @doc 奇遇选项
-spec choice(pos_integer(), #role{}) -> {ok, #role{}} | {false, string()}.
choice(Choice, Role = #role{lev = Lev, m_encounter = Encounter = #m_encounter{id = Id}}) ->
    case check_answer(Choice, Lev, Id, Role) of
        {ok, _} ->
            NewEncounter = Encounter#m_encounter{choice = Choice},
            NewRole = Role#role{m_encounter = NewEncounter},
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检测答题条件
check_answer(Choice, Lev, Id, Role) when Id > 0 ->
    LimitLev = ?encounter_lev,
    case encounter_data:get_reward(Id) of
        RewardDataList when is_list(RewardDataList), Lev < LimitLev ->
            {false, ?T("等级不足，无法参加奇遇冒险")};
        RewardDataList when is_list(RewardDataList) ->
            case lists:keyfind(Choice, 1, RewardDataList) of
                {Choice, DropIds} ->
                    RewardList =
                        case drop_lib:common_drop(Role, DropIds) of
                            [{_, DropItems, _, _}] ->
                                [{Bid,Val} || {Bid,_,Val} <- DropItems];
                            _ ->
                                []
                        end,
                    {ok, RewardList};
                _ ->
                    {false, ?T("没有该选项")}
            end;
        _ ->
            {false, ?T("数据配置错误")}
    end;
check_answer(_, _, _, _) ->
    {false, ?T("当前未触发英雄物语")}.

%%给刷新题目加定时器
set_timer(Role = #role{lev = Lev, m_encounter = #m_encounter{id = 0, update_time = LastTime, must_id = 0}}) ->
    LimitLev = ?encounter_lev,
    case Lev < LimitLev of
        true ->
            Role;
        _ ->
            Now = date:unixtime(),
            TodayZeroUnixtime = date:unixtime(zero),
            case date:day_diff(LastTime, Now) > 0 of
                %%上次刷新超过一天 马上刷
                true ->
                    {ok, NewRole} = update_question(Role),
                    NewRole;
                _ ->
                    EncounterUpdateTime = [{FirstStartTime, FirstEndTime} | _Rest] = lists:keysort(1, ?encounter_update_time),
                    case [{OldStartTime, OldEndTime} || {OldStartTime, OldEndTime} <- EncounterUpdateTime, OldEndTime < Now - TodayZeroUnixtime, OldStartTime > LastTime - TodayZeroUnixtime] of
                        %%经过了刷新时间 马上刷
                        [_ | _] ->
                            {ok, NewRole} = update_question(Role),
                            NewRole;
                        _ ->
                            case [{StartTime, EndTime} || {StartTime, EndTime} <- EncounterUpdateTime, EndTime >= Now - TodayZeroUnixtime, StartTime > LastTime - TodayZeroUnixtime] of
                                [] when FirstStartTime < FirstEndTime ->
                                    Timeout = date:unixtime({next_day, Now}) + util:rand(FirstStartTime, FirstEndTime) - Now,
                                    Timer = #timer{id = encounter, timeout = Timeout * 1000, m = ?MODULE, f = update_question, a = []},
                                    TimerRole = role_timer:set(Timer, Role),
                                    TimerRole;
                                [{SecondStartTime, SecondEndTime} | _] when SecondStartTime < SecondEndTime ->
                                    Timeout = max(1, date:unixtime(zero) + util:rand(SecondStartTime, SecondEndTime) - Now),
                                    Timer = #timer{id = encounter, timeout = Timeout * 1000, m = ?MODULE, f = update_question, a = []},
                                    TimerRole = role_timer:set(Timer, Role),
                                    TimerRole;
                                _ ->
                                    Role
                            end
                    end
            end
    end;
set_timer(Role = #role{m_encounter = #m_encounter{id = 0}}) ->
    {ok, NewRole} = update_question(Role),
    NewRole;
set_timer(Role) ->
    Role.

%%筛选题目Id
filtrate_question(PartnerHadList, LastId, Lev, MaxPower) ->
    EncounterQuestions = encounter_data:get_question(),
    case filtrate_partner(PartnerHadList, EncounterQuestions, LastId, Lev, MaxPower, []) of
        [] ->
            false;
        FiltrateList ->
            case util:rand_list(FiltrateList, 2) of
                {NewId, _} ->
                    NewId;
                _ ->
                    false
            end
    end.

%%筛选符合的题目Id
filtrate_partner(_, [], _, _, _, FiltrateList) ->
    FiltrateList;
filtrate_partner(PartnerHadList, [{Id, BaseId, Star, Weight, NeedPower, NeedLev} | Rest], LastId, Lev, MaxPower, FiltrateList) ->
    case lists:keyfind(BaseId, 1, PartnerHadList) of
        {BaseId, _, _, PartnerStar} when PartnerStar >= Star, BaseId =/= LastId, Lev >= NeedLev, MaxPower >= NeedPower ->
            filtrate_partner(PartnerHadList, Rest, LastId, Lev, MaxPower, [{Id, Weight} | FiltrateList]);
        _ ->
            filtrate_partner(PartnerHadList, Rest, LastId, Lev, MaxPower, FiltrateList)
    end;
filtrate_partner(_, _, _, _, _, FiltrateList) ->
    FiltrateList.

