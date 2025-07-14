%%----------------------------------------------------
%% 宠物事件处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(home_pet_evt).
-export([
    set_add_vigor/1
    ,set_add_vigor2/1
    ,set_evt_clock/2
    ,do_set_next_evt/1
    ,check_home_pet_out/1
    ,do_check_out/1
    ,do_out/2
    ,do_calc_count/2
    ,do_calc_go_home/1
]).
-export([
    gm_home_pet_test/5
]).
-include("common.hrl").
-include("role.hrl").
-include("home_pet.hrl").
-include("timer.hrl").
-include("package.hrl").
-include("item.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc gm:宠物测试出行事件
gm_home_pet_test(_Role, _FoodId, _ItemId, Count, Msg) when Count =< 0 -> Msg;
gm_home_pet_test(Role = #role{m_home_pet = MPet}, FoodId, ItemId, Count, Msg) ->
    case gm_do_out(Role, FoodId, ItemId) of
        {CityId, EvtList} ->  %% 判断为宠物出行了
            MsgList = to_gm_msg(EvtList, util:fbin(?T("次数:~w, 城市:~w, 事件:\n"), [Count, CityId])),
            AMsg2 = <<MsgList/binary, Msg/binary>>,
            gm_home_pet_test(Role, FoodId, ItemId, Count - 1, AMsg2);
        _ ->
            MsgList = util:fbin(?T("次数:~w, 出行失败\n"), [Count]),
            gm_home_pet_test(Role, FoodId, ItemId, Count - 1, <<MsgList/binary, Msg/binary>>)
    end.
gm_do_out(Role, FoodId, ItemId) ->
    RandList = gm_get_rand_citys(FoodId, ItemId),
    case util:rand_list(RandList, 2) of
        {CityId, _} ->
            NeedTime = home_pet_data:get_time(CityId),
            EvtList = gm_get_rand_city_evt_list(ItemId, CityId),
            StartTime = date:unixtime(),
            EndTime = StartTime + NeedTime,
            case do_fire_evt(Role, EvtList, StartTime, EndTime, 1, []) of
                {_NewNextId, FireEvtList} ->
%%                    {_, FireEvtList} = do_fire_evt(Role, EvtList, StartTime, EndTime, 1, [{StartTime, ?home_pet_evt_out}, {EndTime, ?home_pet_evt_home}]),
                    {CityId, FireEvtList};
                _ ->
                    ?INFO("宠物出行事件随机为[]，不予以出行, 先排查:~w", [{CityId, EvtList}]),
                    false
            end;
        _ ->
            false
    end.
%% 出行计算出城市随机列表
gm_get_rand_citys(FoodId, ItemId) ->
    case item_data:get(FoodId) of
        #item_base{effect = Effect} ->
            CityList = list_util:keyfind(?item_effect_home_pet_city_list, Effect, []),
            RandList = [{IdT, home_pet_data:get_pro(IdT)} || IdT <- CityList],
            case item_data:get(ItemId) of
                #item_base{effect = Effect} ->
                    AddCityProList = list_util:keyfind(?item_effect_home_pet_city_rio, Effect, []),
                    Fun = fun({CityId, AddPro}, Acc) ->
                        OldPro = list_util:keyfind(CityId, Acc, 0),
                        lists:keyreplace(CityId, 1, Acc, {CityId, AddPro + OldPro})
                          end,
                    lists:foldl(Fun, RandList, AddCityProList);
                _ ->
                    RandList
            end;
        _ ->
            []
    end.
%% 出行计算出城市事件随机权重列表
gm_get_rand_city_evt_list(ItemId, CityId) ->
    EvtList1 = home_pet_data:get_evt_list(CityId),
    case item_data:get(ItemId) of
        #item_base{effect = Effect} ->
            AddCityProList = list_util:keyfind(?item_effect_home_pet_city_rio, Effect, []),
            Fun = fun(EvtId, Acc) ->
                case home_pet_data:get_evt_pro(EvtId) of
                    {EvtId, Pro, Arge, LimitCount} ->
                        [Type|_] = home_pet_data:get_evt_type(EvtId),
                        AddPro = list_util:keyfind(Type, AddCityProList, 0),
                        [{EvtId, Pro + AddPro, Arge, LimitCount} | Acc];
                    _ ->
                        Acc
                end
                  end,
            lists:foldl(Fun, [], EvtList1);
        _ ->
            [home_pet_data:get_evt_pro(EidT) || EidT <- EvtList1]
    end.
to_gm_msg([], Msg) -> Msg;
to_gm_msg([{_EvtId, _Time, 1, _EvtAward} | EvtList], AMsg) ->
    to_gm_msg(EvtList, AMsg);
to_gm_msg([{EvtId, _Time, EEId, EvtAward} | EvtList], AMsg) ->
    case home_pet_data:get_evt_is_notice(EEId) of
        ?false when EEId =/= 2 -> to_gm_msg(EvtList, AMsg);
        _ ->
            Fun = fun({Bid, Num}, AccMsg) ->
                #item_base{name = Name} = item_data:get(Bid),
                Msg = util:fbin(?T("        id：~w  名称:~ts  数量:~w \n"), [Bid, Name, Num]),
                <<AccMsg/binary, Msg/binary>>
            end,
            PtnMsg1 = lists:foldl(Fun, util:fbin(?T("   触发事件:~w, 子事件:~w 奖励:\n"), [EvtId, EEId]), EvtAward),
            AMsg2 = <<AMsg/binary, PtnMsg1/binary>>,
            to_gm_msg(EvtList, AMsg2)
    end.

%% @doc 设置精力回复
-spec set_add_vigor(#role{}) -> {ok, #role{}}.
set_add_vigor(Role = #role{m_home_pet = MPet = #m_home_pet{vigor_time = VigorTime, state = ?home_pet_state_home}}) ->
    Now = date:unixtime(),
    CdTime =
    case VigorTime >= Now of
        true ->
            max(1, VigorTime - Now);
        _ ->
            home_pet_data:get_const(power_recovery_speed)
    end,
%%    CdTime = home_pet_data:get_const(power_recovery_speed),
    Role1 = Role#role{m_home_pet = MPet#m_home_pet{vigor_time = Now + CdTime}},
    Role2 = role_timer:set(#timer{id = home_pet_add_vigor, timeout = CdTime*1000, m = ?MODULE, f = set_add_vigor2, a = []}, Role1),
    home_pet_lib:push_vigor(Role2),
    {ok, Role2};
set_add_vigor(Role) ->
    {ok, Role}.
set_add_vigor2(Role = #role{m_home_pet = MPet = #m_home_pet{state = ?home_pet_state_home, vigor = Vigor}}) ->
    MaxVigor = home_pet_data:get_const(power_upper_limit),
    case Vigor >= MaxVigor of
        true ->
            {ok, Role};
        _ ->
            Now = date:unixtime(),
            CdTime = home_pet_data:get_const(power_recovery_speed),
            Role1 = Role#role{m_home_pet = MPet#m_home_pet{vigor = min(MaxVigor, Vigor + 1), vigor_time = Now + CdTime}},
            Role2 = role_timer:set(#timer{id = home_pet_add_vigor, timeout = CdTime*1000, m = ?MODULE, f = set_add_vigor2, a = []}, Role1),
            home_pet_lib:push_vigor(Role2),
            {ok, Role2}
    end;
set_add_vigor2(Role) ->
    {ok, Role}.

%% @doc 宠物设置行囊后，处理出行定时器相关
-spec check_home_pet_out(#role{}) -> {ok, #role{}}.
check_home_pet_out(Role = #role{m_home_pet = MPet = #m_home_pet{state = ?home_pet_state_home, set_item = SetItem}}) ->
    case lists:keymember(?home_pet_bag_hood, 1, SetItem) of
        true ->
            Now = date:unixtime(),
            CdTime = home_pet_data:get_const(travel_judgement_interval),
            Role1 = Role#role{m_home_pet = MPet#m_home_pet{calc_time = Now + CdTime}},
            Role2 = role_timer:set(#timer{id = home_pet_check_out, timeout = CdTime*1000, m = ?MODULE, f = do_check_out, a = []}, Role1),
            {ok, Role2};
        _ ->
            Role2 = role_timer:del(home_pet_check_out, Role),
            {ok, Role2}
    end;
check_home_pet_out(Role) ->
    {ok, Role}.

%% @doc 设置事件闹钟
set_evt_clock(Role = #role{m_home_pet = MHomePet = #m_home_pet{state = ?home_pet_state_out, evt_list = EvtList, acc_evts = AccEvts}}, out) ->
    Role1 =
    case lists:keyfind(?home_pet_evt_out, 3, EvtList) of
        {EvtId, Time, _, EvtAward} ->
            case lists:keymember(EvtId, 1, AccEvts) of
                true -> Role;
                _ ->
                    sys_conn:pack_send(26108, {[{EvtId, Time, ?home_pet_evt_out, EvtAward}]}),
                    Role#role{m_home_pet = MHomePet#m_home_pet{acc_evts = [{EvtId, Time, ?home_pet_evt_out, EvtAward} | AccEvts]}}
            end;
        _ ->
            Role
    end,
    do_set_next_evt(Role1);
set_evt_clock(Role = #role{m_home_pet = MHomePet = #m_home_pet{state = ?home_pet_state_out, evt_list = EvtList, acc_evts = AccEvts}}, EvtId) ->
    Role1 =
    case lists:keyfind(EvtId, 1, EvtList) of
        {EvtId, Time, ?home_pet_evt_home, EvtAward} ->
            sys_conn:pack_send(26108, {[{EvtId, Time, ?home_pet_evt_home, EvtAward}]}),
            RoleT1 = Role#role{m_home_pet = MHomePet#m_home_pet{acc_evts = [{EvtId, Time, ?home_pet_evt_home, EvtAward} | AccEvts]}},
            do_calc_go_home(RoleT1);
        {EvtId, Time, EEId, EvtAward} ->
            sys_conn:pack_send(26108, {[{EvtId, Time, EEId, EvtAward}]}),
            case home_pet_data:get_evt_is_notice(EEId) of
                ?false -> Role;
                _ -> Role#role{m_home_pet = MHomePet#m_home_pet{acc_evts = [{EvtId, Time, EEId, EvtAward} | AccEvts]}}
            end;
        _ ->
            Role
    end,
    do_set_next_evt(Role1);
set_evt_clock(Role, _EvtId) ->
    {ok, Role}.
do_set_next_evt(Role = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_out, evt_list = EvtList, do_evts = DoEvts, acc_evts = AccEvts}}) ->
    Now = date:unixtime(),
    case lists:keysort(2, [{EId, ETime} || {EId, ETime, EEid, _} <- EvtList, ETime >= Now andalso
        (not lists:member(EId, DoEvts)) andalso (not lists:keymember(EId, 1, AccEvts)) andalso home_pet_data:get_evt_is_notice(EEid) == ?true]) of
        [{EvtId, Time}|_] ->
            NRole = role_timer:set(#timer{id = home_pet_set_evt_time, timeout = (Time - Now)*1000, m = ?MODULE, f = set_evt_clock, a = [EvtId]}, Role),
            {ok, NRole};
        _ ->
            check_home_pet_out(Role)
    end;
do_set_next_evt(Role) ->
    {ok, Role1} = check_home_pet_out(Role),
    set_add_vigor(Role1).
%% 计算回家时数据
do_calc_go_home(Role = #role{m_home_pet = MPet = #m_home_pet{start_time = StartTime, acc_out_time = AccTime, end_time = EndTime, set_item = SetItem}}) ->
%%    AddItem = get_drop_item(SetItem, [?home_pet_bag_hood, ?home_pet_bag_item], []),
    AddItem = [],
    NewSetItem = to_next_item(SetItem),
    NRole = Role#role{m_home_pet = MPet#m_home_pet{
        state = ?home_pet_state_home
        ,set_item = NewSetItem
        ,calc_time = EndTime + home_pet_data:get_const(travel_judgement_interval)
        ,vigor_time = EndTime + home_pet_data:get_const(power_recovery_speed)
        ,acc_out_time = AccTime + EndTime - StartTime
    }},
    NewRole = do_calc_count(NRole, AddItem),
    home_pet_lib:info(NewRole),
    NewRole1 = role_trigger:fire([#evt_travel_time{time = EndTime - StartTime}], NewRole),
    NewRole1.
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

%% @doc 宠物回家时计算行囊变更
do_calc_count(NRole, []) -> NRole;
do_calc_count(Role, AddItem) ->
    Fun = fun(Id, Acc) ->
        case package:fetch(?package_type_pet, Id, Role) of
            {ok, #item{base_id = BaseId, extra = Extra}} ->
                Count = list_util:keyfind(?item_extra_pet_item_use_count, Extra, 1),
                case Count > 0 of
                    true -> [{BaseId, 1} | Acc];
                    _ -> Acc
                end;
            _ -> Acc
        end
    end,
    Loss = lists:foldl(Fun, [], AddItem),
    GL = format:val_to_loss(Loss, pet_item_base_id),
    case role_gain:do(Role, GL) of
        {ok, NRole} ->
            log:log_gain(GL, Role, NRole, ?log_home_pet_expend, util:fbin("萌宠出行扣除食物:id:~w; bid:~w", [AddItem, Loss])),
            NRole;
        _ ->
            ?ERR("[~ts]id:~w宠物出行时扣除~w失败，猜测是行囊数据异常， 仔细排查！！！！", [Role#role.name, Role#role.id, AddItem]),
            fail
    end.

%% @doc 判断是否出行
-spec do_check_out(#role{}) -> {ok, #role{}}.
do_check_out(Role = #role{m_home_pet = #m_home_pet{vigor = Vigor}}) ->
    Rio = round(1000 * Vigor / home_pet_data:get_const(power_upper_limit)),
    case util:rand(1, 1000) =< Rio of
        true ->
            Now = date:unixtime(),
            case do_out(Role, Now) of
                no_item ->
                    {ok, Role};
                {ok, NRole = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_out}}} ->  %% 判断为宠物出行了
                    NRole2 = role_timer:del(home_pet_add_vigor, NRole),
                    {ok, NewRole} = set_evt_clock(NRole2, out),
                    home_pet_lib:info(NewRole),
                    {ok, NewRole};
                {_, NRole} ->
                    check_home_pet_out(NRole)
            end;
        _ -> %% 没有触发出行 设置下次定时器
            check_home_pet_out(Role)
    end.
%% 出行的所有数据计算在这
do_out(Role = #role{m_home_pet = MPet = #m_home_pet{next_evt_id = NextId, vigor = Vigor, set_item = SetItem,  acc_out_count = AccOutTime}}, StartTime) ->
    case get_rand_citys(Role, SetItem) of
        RandList = [_|_] ->
            case [IdT || {IdT, _} <- RandList, Vigor < home_pet_data:get_expend_vigor(IdT)] of
                [] ->
                    case util:rand_list(RandList, 2) of
                        {CityId, _} ->
                            ExpendVigor = home_pet_data:get_expend_vigor(CityId),
                            NeedTime = home_pet_data:get_time(CityId),

                            EvtList = get_rand_city_evt_list(Role, SetItem, CityId),
                            EndTime = StartTime + NeedTime,
                            case do_fire_evt(Role, EvtList, StartTime, EndTime, NextId, []) of
                                {NewNextId, FireEvtList} ->
                                    AddItem = get_drop_item(SetItem, [?home_pet_bag_hood, ?home_pet_bag_item], []),
%%                            Role1 = do_calc_count(Role, AddItem),
                                    case do_calc_count(Role, AddItem) of
                                        Role1 when is_record(Role1, role) ->
                                            NewSetItem = [{Id, Item} || {Id, Item} <- SetItem, lists:member(Id, [?home_pet_bag_next_hood, ?home_pet_bag_next_item])],
                                            NRole = Role1#role{m_home_pet = MPet#m_home_pet{
                                                vigor = max(0, Vigor - ExpendVigor)
                                                ,state = ?home_pet_state_out
                                                ,end_time = EndTime
                                                ,start_time = StartTime
                                                ,city = CityId
                                                ,evt_list = FireEvtList
                                                ,do_evts = []
                                                ,next_evt_id = NewNextId
                                                ,acc_out_count = AccOutTime + 1
                                                ,set_item = NewSetItem
                                            }},
                                            {ok, NRole};
                                        _ ->
                                            no_item
                                    end;
                                _ ->
                                    ?INFO("宠物出行事件随机为[]，不予以出行, 先排查:~w", [{CityId, EvtList}]),
                                    {false, Role}
                            end;
                        _ -> %% 配置出错会到这里来
                            ?ERR("宠物出行食物城市配置可能出错:~w", [SetItem]),
                            {false, Role}
                    end;
                _ -> %% 精力不足会到这里来
                    {false, Role}
            end;
        no_item ->
            no_item
    end.
%% 出行计算出城市随机列表
get_rand_citys(Role, SetItem) ->
    Id = list_util:keyfind(?home_pet_bag_hood, SetItem, 0),
    case package:fetch(?package_type_pet, Id, Role) of
        {ok, #item{base_id = Bid}} ->
            case item_data:get(Bid) of
                #item_base{effect = Effect} ->
                    CityList = list_util:keyfind(?item_effect_home_pet_city_list, Effect, []),
                    RandList = [{IdT, home_pet_data:get_pro(IdT)} || IdT <- CityList],
                    get_rand_city_list(Role, SetItem, RandList);
                _ ->
                    ?ERR("宠物出行食物配置出错:~w", [Bid]),
                    no_item
            end;
        _ ->
            ?ERR("宠物出行食物配置出错:~w", [SetItem]),
            no_item
    end.
%% 出行计算出城市随机权重列表
get_rand_city_list(Role, SetItem, CityList) ->
    Id = list_util:keyfind(?home_pet_bag_item, SetItem, 0),
    case package:fetch(?package_type_pet, Id, Role) of
        {ok, #item{base_id = Bid}} ->
            case item_data:get(Bid) of
                #item_base{effect = Effect} ->
                    AddCityProList = list_util:keyfind(?item_effect_home_pet_city_rio, Effect, []),
                    Fun = fun({CityId, AddPro}, Acc) ->
                        OldPro = list_util:keyfind(CityId, Acc, 0),
                        lists:keyreplace(CityId, 1, Acc, {CityId, AddPro + OldPro})
                    end,
                    lists:foldl(Fun, CityList, AddCityProList);
                _ ->
                    CityList
            end;
        _ ->
            CityList
    end.
%% 出行计算出城市事件随机权重列表
get_rand_city_evt_list(Role, SetItem, CityId) ->
    EvtList1 = home_pet_data:get_evt_list(CityId),
    Id = list_util:keyfind(?home_pet_bag_item, SetItem, 0),
    case package:fetch(?package_type_pet, Id, Role) of
        {ok, #item{base_id = Bid}} ->
            case item_data:get(Bid) of
                #item_base{effect = Effect} ->
                    AddCityProList = list_util:keyfind(?item_effect_home_pet_city_rio, Effect, []),
                    Fun = fun(EvtId, Acc) ->
                        case home_pet_data:get_evt_pro(EvtId) of
                            {EvtId, Pro, Arge, LimitCount} ->
                                [Type|_] = home_pet_data:get_evt_type(EvtId),
                                AddPro = list_util:keyfind(Type, AddCityProList, 0),
                                [{EvtId, Pro + AddPro, Arge, LimitCount} | Acc];
                            _ ->
                                Acc
                        end
                    end,
                    lists:foldl(Fun, [], EvtList1);
                _ ->
                    [home_pet_data:get_evt_pro(EidT) || EidT <- EvtList1]
            end;
        _ ->
            [home_pet_data:get_evt_pro(EidT) || EidT <- EvtList1]
    end.
%% 出行计算触发了哪些事件
do_fire_evt(_Role, [], _CalcTime, _EndTime, _NextId, []) ->
    false;
do_fire_evt(Role, [], CalcTime, EndTime, NextId, L) ->
    TimeGap = max(1, (EndTime - CalcTime - 1) div (length(L))),
    L1 = [{CalcTime, ?home_pet_evt_out}, {EndTime, ?home_pet_evt_home}] ++ ran_time(list_util:shuffle(L), TimeGap, CalcTime + 1, EndTime - 1, []),
    set_evt_id(Role, NextId, lists:keysort(1, L1), []);
do_fire_evt(Role, [{EvtId, Pro, DoCountArge, LimitCount} | EvtList], CalcTime, EndTime, NextId, L) when DoCountArge > 0 ->
    DoCount = (EndTime - CalcTime) div DoCountArge,
    EvtRandList = home_pet_data:get_evt_son_ids(EvtId),
    EvtL = do_rand_count(EvtRandList, EvtId, Pro, DoCount, LimitCount, 0, []),
    do_fire_evt(Role, EvtList, CalcTime, EndTime, NextId, EvtL ++ L);
do_fire_evt(Role, [_ | EvtList], CalcTime, EndTime, NextId, L) ->
    do_fire_evt(Role, EvtList, CalcTime, EndTime, NextId, L).
%% 随机出事件触发时间
ran_time([EId | L], TimeGap, CalcTime, EndTime, []) when is_integer(EId) ->
    ran_time(L, TimeGap, CalcTime, EndTime, [{CalcTime, EId}]);
ran_time([EId | L], TimeGap, CalcTime, EndTime, RandList = [{_, ?home_pet_evt_out}]) when is_integer(EId)  ->
    ran_time(L, TimeGap, CalcTime, EndTime, [{CalcTime, EId}|RandList]);
ran_time([EId | L], TimeGap, CalcTime, EndTime, RandList = [{_, ?home_pet_evt_home}]) when is_integer(EId)  ->
    ran_time(L, TimeGap, CalcTime, EndTime, [{CalcTime, EId}|RandList]);
ran_time([EId | L], TimeGap, CalcTime, EndTime, RandList = [{_, ?home_pet_evt_out}, {_, ?home_pet_evt_home}]) when is_integer(EId)  ->
    ran_time(L, TimeGap, CalcTime, EndTime, [{CalcTime, EId} | RandList]);

ran_time([], _TimeGap, _CalcTime, _EndTime, RandList) -> RandList;
ran_time(_, _TimeGap, CalcTime, EndTime, RandList) when CalcTime > EndTime -> RandList;
ran_time([{Time, EId} | L], TimeGap, CalcTime, EndTime, RandList) ->
    ran_time(L, TimeGap, CalcTime + TimeGap, EndTime, [{Time, EId} | RandList]);
ran_time([EId | L], TimeGap, CalcTime, EndTime, RandList) ->
    case util:rand(CalcTime, CalcTime + TimeGap) of
        RandTime when RandTime < EndTime ->
            ran_time(L, TimeGap, CalcTime + TimeGap, EndTime, [{RandTime, EId} | RandList]);
        _ ->
            ran_time(L, TimeGap, CalcTime + TimeGap, EndTime, RandList)
    end.
%% 随机出事件子id
do_rand_count(_EvtRandList, _EvtId, _Pro, _DoCount, LimitCount, _Count, L) when length(L) >= LimitCount -> L;
do_rand_count(_EvtRandList, _EvtId, _Pro, DoCount, _LimitCount, Count, L) when Count >= DoCount -> L;
do_rand_count(EvtRandList, EvtId, Pro, DoCount, LimitCount, Count, L) ->
    case util:rand(1, 1000) =< Pro of
        true ->
            EvtSId = list_util:rand(EvtRandList),
            do_rand_count(EvtRandList, EvtId, Pro, DoCount, LimitCount, Count + 1, [EvtSId | L]);
        _ ->
            do_rand_count(EvtRandList, EvtId, Pro, DoCount, LimitCount, Count + 1, L)
    end.
%% 设置唯一id
set_evt_id(_Role, NextId, [], L) ->
    case lists:keyfind(?home_pet_evt_home, 3, L) of
        {EId, EvtTime, EvtSId, _} ->
            Fun = fun({_EIdT, _EvtTimeT, EvtSIdT, EvtAwardT}, Acc) ->
                case home_pet_data:get_evt_award_type(EvtSIdT) of
                    ?true ->
                        Acc ++ EvtAwardT;
                    _ ->
                        Acc
                end
            end,
            EvtAward1 = lists:foldl(Fun, [], L),
            EvtAward = item_lib:merge(EvtAward1, []),
            case EvtAward of
                [] ->
                    ?INFO("宠物出行回家事件奖励为[]:~w", [L]),
                    false;
                _ ->
                    {NextId, lists:keyreplace(?home_pet_evt_home, 3, L, {EId, EvtTime, EvtSId, EvtAward})}
            end;
        _ ->
            {NextId, L}
    end;
set_evt_id(Role, NextId, [{EvtTime, EvtSId} | Other], L) ->
    EvtAward1 = home_pet_data:get_evt_award(EvtSId),
    EvtAward2 = get_drop_award(Role, EvtSId),
    EvtAward = item_lib:merge(EvtAward1, EvtAward2),
    set_evt_id(Role, NextId + 1, Other, [{NextId, EvtTime, EvtSId, EvtAward} | L]).
get_drop_award(Role, EvtSId) ->
    DropIds = home_pet_data:get_evt_drop_ids(EvtSId),
    case drop_lib:common_drop(Role, DropIds) of
        [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
        _ -> []
    end.