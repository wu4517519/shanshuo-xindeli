%%----------------------------------------------------
%% 萌宠出行
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(home_pet).
-export([
    check_name/1
    ,do_login/2
]).
-include("common.hrl").
-include("role.hrl").
-include("login.hrl").
-include("home_pet.hrl").
-include("item.hrl").
-include("package.hrl").
-include("trigger.hrl").

%% @doc 角色登录时宠物处理， 计算出当前最新状态
%% 如果在家且行囊不满，不处理
%% 如果当前出行：1、计算是否回家 2、计算是否第二次出行 3、计算是否第二次回家
%% 如果当前在家：1、计算是否出行 2、计算是否回家 3、计算是否第二次出行 4、计算是否第二次回家
-spec do_login(#role{}, integer()) -> #role{}.
do_login(Role = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_none}}, _Now) -> Role;
do_login(Role = #role{m_home_pet = MPet = #m_home_pet{state = ?home_pet_state_out,  evt_list = EvtList, do_evts = DoEvts, acc_evts = AccEvt,  end_time = EndTime}}, Now) when EndTime >= Now ->
    NAccEvt = [{EId, ETime, EEid, EAward} || {EId, ETime, EEid, EAward} <- EvtList,
        ETime =< Now andalso (not lists:member(EId, DoEvts)) andalso (not lists:keymember(EId, 1, AccEvt)) andalso home_pet_data:get_evt_is_notice(EEid) == ?true],
    NRole = Role#role{m_home_pet = MPet#m_home_pet{
        acc_evts = NAccEvt ++ AccEvt
    }},
    NRole;
do_login(Role = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_home, calc_time = CalcTime}}, Now) when CalcTime >= Now ->
    do_calc_vigor(Role, Now);
do_login(Role = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_home}}, Now) ->
    case do_calc_out(Role, Now) of
        no_item -> %% 行囊无道具 不再计算出行
            do_calc_vigor(Role, Now);
        NRole when is_record(NRole, role) ->
            do_login(NRole, Now);
        _Err ->
            ?ERR("计算宠物出行，存在未处理的返回值:~w", [_Err]),
            Role
    end;
do_login(Role = #role{m_home_pet = MPet = #m_home_pet{acc_out_time = AccTime, start_time = StartTime, state = ?home_pet_state_out, evt_list = EvtList, do_evts = DoEvts,
    acc_evts = AccEvt, end_time = EndTime, set_item = SetItem}}, Now) ->
%%    AddItem = get_drop_item(SetItem, [?home_pet_bag_hood, ?home_pet_bag_item], []),
    AddItem = [],
    NewSetItem = to_next_item(SetItem),
    NAccEvt = [{EId, ETime, EEid, EAward} || {EId, ETime, EEid, EAward} <- EvtList,
        ETime =< EndTime andalso (not lists:member(EId, DoEvts)) andalso (not lists:keymember(EId, 1, AccEvt)) andalso home_pet_data:get_evt_is_notice(EEid) == ?true],
    NRole = Role#role{m_home_pet = MPet#m_home_pet{
        state = ?home_pet_state_home
        ,acc_evts = NAccEvt ++ AccEvt
        ,set_item = NewSetItem
        ,calc_time = EndTime + home_pet_data:get_const(travel_judgement_interval)
        ,vigor_time = EndTime + home_pet_data:get_const(power_recovery_speed)
        ,acc_out_time = AccTime + EndTime - StartTime
    }},
    NewRole = home_pet_evt:do_calc_count(NRole, AddItem),
    NewRole1 = role_trigger:fire([#evt_travel_time{time = EndTime - StartTime}], NewRole),
    do_login(NewRole1, Now);
do_login(Role = #role{m_home_pet = MPet}, _Now) ->
    ?ERR("萌宠出行登录计算流程出错:~w", [MPet]),
    Role.
do_calc_vigor(Role = #role{m_home_pet = MPet = #m_home_pet{vigor = OldVigor, vigor_time = OldVTime}}, Now) ->
    case Now > OldVTime andalso OldVTime > 0 of
        true ->
            MaxVigor = home_pet_data:get_const(power_upper_limit),
            AccTime = Now - OldVTime,
            AddVigor = 1 + AccTime div home_pet_data:get_const(power_recovery_speed),
            Vigor = min(MaxVigor, OldVigor + AddVigor),
            VTime = OldVTime + (home_pet_data:get_const(power_recovery_speed)) * AddVigor,
            Role#role{m_home_pet = MPet#m_home_pet{vigor = Vigor, vigor_time = VTime}};
        _ ->
            Role
    end.

%% 回家时行囊计算
get_drop_item(_SetItem, [], L) -> L;
get_drop_item(SetItem, [Id | Ids], L) ->
    case lists:keyfind(Id, 1, SetItem) of
        {_, ItemId} ->
            get_drop_item(SetItem, Ids, [ItemId | L]);
        _ ->
            get_drop_item(SetItem, Ids, L)
    end.
to_next_item(SetItem) ->
    [{Id - 2, Item} || {Id, Item} <- SetItem, lists:member(Id, [?home_pet_bag_next_hood, ?home_pet_bag_next_item])].

%% 出行判断
do_calc_out(RoleT = #role{m_home_pet = MPet = #m_home_pet{vigor = OldVigor, vigor_time = OldVTime, calc_time = OldCalcTime, set_item = SetItem}}, _Now) ->
    MaxVigor = home_pet_data:get_const(power_upper_limit),
    {Vigor, VTime} = case OldVTime > OldCalcTime of
        true -> {OldVigor, OldVTime};
        _ ->
            AccTime = OldCalcTime - OldVTime,
            AddVigor = 1 + AccTime div home_pet_data:get_const(power_recovery_speed),
            {min(MaxVigor, OldVigor + AddVigor), OldVTime + (home_pet_data:get_const(power_recovery_speed)) * AddVigor}
    end,
    Role = RoleT#role{m_home_pet = MPet#m_home_pet{vigor = Vigor, vigor_time = VTime}},
    case lists:keymember(?home_pet_bag_hood, 1, SetItem) of
        true ->
            Rio = round(1000 * Vigor / MaxVigor),
            case util:rand(1, 1000) =< Rio of
                true ->
                    case home_pet_evt:do_out(Role, OldCalcTime) of
                        no_item -> no_item;
                        {ok, NRole} -> NRole;
                        {false, NRole} -> do_no_out(NRole)
                    end;
                _ -> %% 没有触发出行 计算好下次触发的数据
                    do_no_out(Role)
            end;
        _ ->
            no_item
    end.
%% 出行判断失败 计算下次出行数据
do_no_out(Role = #role{m_home_pet = MPet = #m_home_pet{calc_time = CalcTime}}) ->
    Role#role{m_home_pet = MPet#m_home_pet{calc_time = CalcTime + home_pet_data:get_const(travel_judgement_interval)}}.


%% @doc 检查名宠物字是否合法
-spec check_name(binary()) -> {false, binary()} | {ok, binary()}.
check_name(<<"【"/utf8, _Bin/binary>>) ->
    {false, ?T("名字不合法")};
check_name(Name) ->
    Name1 = ?l2b([string_util:trim(?b2l(Name))]),
    NLen = string_util:name_width(Name1),
    if
        NLen < ?role_name_min_len orelse NLen > ?role_name_max_len ->
            {false, ?T("名字长度为2~6个汉字")};
        true ->
            case keyword:check(name, Name1) of
                false -> {false, ?T("名字不合法")};
                true -> {ok, Name}
            end
    end.

