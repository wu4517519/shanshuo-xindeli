%%----------------------------------------------------
%% 冒险探索操作处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(adventure_action).
-export([
    do_evt/2
    ,combat_over/4
    ,rand_good/2
]).
-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("adventure.hrl").
-include("gain.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("pos.hrl").
-include("map.hrl").
-include("unit.hrl").
-include("vip.hrl").
-include("buff.hrl").
-include("game_assets.hrl").
-include("partner.hrl").
-include("formation.hrl").
-include("trigger.hrl").
-include("say.hrl").
-include("guild.hrl").

%% @doc 随机商品
-spec rand_good(#role{}, list()) -> tuple().
rand_good(#role{m_adventure = #m_adventure{shop_list = ShopList}}, List) ->
    NewList = [I || I = {Id, _} <- List, check_good_can_out(adventure_data:get_exch(Id), ShopList)],
    util:rand_list(NewList, 2);
rand_good(ShopList, List) ->
    NewList = [I || I = {Id, _} <- List, check_good_can_out(adventure_data:get_exch(Id), ShopList)],
    util:rand_list(NewList, 2).
check_good_can_out(#{good_group := Group, round_max := Max}, ShopList) when Max > 0 ->
    Max > length([1 || #{exec_id := Id} <- ShopList, maps:get(good_group, adventure_data:get_exch(Id), 0) =:= Group]);
check_good_can_out(_, _) ->
    true.

%% @doc 房间事件操作
-spec do_evt(#role{}, #{}) -> ok | {ok, #role{}} | {false, binary()}.
do_evt(Role = #role{m_adventure = #m_adventure{boss_room = BossRoom, room_list = RoomList}}, Args = #{room_id := RoomId, ext := ExtList}) ->
    IsPid = util:get(adventure_is_combat, 0),
    IsAutoGet = list_util:keyfind(4, ExtList, 0),
    case combat_lib:in_type_combat(Role, ?COMBAT_TYPE_ADVENTURE) of
        true ->
            {false, ?T("正在战斗")};
        false when is_pid(IsPid) andalso IsAutoGet =:= ?false ->
            {false, ?T("正在连续战斗中，请稍候")};
        false ->
            case lists:keyfind(RoomId, #a_room.id, RoomList) of
                false ->
                    {false, ?T("查找不到信息，冒险未开通")};
                Room = #a_room{id = BossRoom, status = ?adventure_status_finish} ->
                    do_evt_(Role, Room, adventure_data:get_evt(adventure_data:get_const(next_floor_evt_id)), Args);
                Room = #a_room{evt_id = EvtId} ->
                    do_evt_(Role, Room, adventure_data:get_evt(EvtId), Args)
            end
    end.
    

%% ----------- BOSS击杀 ----------------------
do_evt_(_Role, #a_room{status = ?adventure_status_doing, ext = MonPList},  #{evt_type := boss}, #{action := ?adventure_action_show}) ->
    HpPer = case MonPList of 
        [{_, HpPer0}] -> HpPer0;
        _ -> 100 
    end,
    sys_conn:pack_send(20624, {HpPer}),
    ok;
do_evt_(Role = #role{power = Power, lev = Lev, m_adventure = MAdventure = #m_adventure{partner_id = PartnerId, id = Id}}, #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = MonPList0}, Evt = #{evt_type := boss, unit_id := UnitId}, Ext = #{action := ?adventure_action_do, ext := ExtList}) ->
    DefPower = maps:get(power, Evt, 0),
    PId = list_util:keyfind(1, ExtList, PartnerId),
    IsAuto = list_util:keyfind(2, ExtList, 0),
    IsContinue = list_util:keyfind(3, ExtList, 0),
    case gen_fight_object(Role, PId) of
        {false, Reason} ->
            {false, Reason};
        {true, FO} ->
            case unit_monster:gen_fight_objects(Lev, UnitId) of
                [] -> {false, ?T("怪物配置有问题")};
                [DefendList0] ->
                    {ok, CombatRole0} = role_convert:do(combat_role, Role),
                    {CombatRole, IsRobot} = 
                    case adventure_data:get_floor(Id) of 
                        #{auto_combat := 1} when IsAuto =:= 1 -> 
                            {CombatRole0#combat_role{is_offline = true, watching = 0}, 1};
                        _ ->
                            {CombatRole0, 0}
                    end,
                    MonPList = case MonPList0 of 
                        [{0,0}] -> [{0,1}];
                        _ -> MonPList0 
                    end,
                    OldRound = util:get(adventure_combat_round, 0),
                    put(adventure_combat_round, OldRound + 1),
                    put(adventure_combat_args, {Evt, Ext, IsAuto, IsContinue}),
                    
                    ShowPanel = util:if_true(IsContinue =:= ?true, false, true),
                    DefendList = combat_lib:init_fight_object_hp(DefendList0, MonPList),
                    #unit_data{name = TargetName, formation = {FormationType, FormationLev}} = unit_data:get(UnitId),
                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{boss, RoomId, EvtId}]}, attack_power => Power, defend_power => DefPower, target_role_name => TargetName, formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, FormationType, FormationLev}], combat_role => CombatRole, is_robot => IsRobot,
                        ext_args => [{is_show_panel, ShowPanel}], other_arge => [{room_id, RoomId}, {ext_list, ExtList}]},
                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_ADVENTURE, [FO], [DefendList], Args) of
                        {false, Reason} -> 
                            {false, Reason};
                        {ok, ComPid} ->
                            put(adventure_is_combat, ComPid),
                            {pass, Role#role{m_adventure = MAdventure#m_adventure{partner_id = PId}}}
                    end 
            end 
    end;

%% ----------- 传送下一层 ----------------------
do_evt_(Role = #role{m_adventure = #m_adventure{id = Id}}, #a_room{status = ?adventure_status_finish}, #{evt_type := next}, #{action := ?adventure_action_do}) ->
    case adventure:goto_floor(Role, Id + 1, 0, evt_next) of 
        {ok, NRole} ->
            {pass, NRole};
        Ret ->
            Ret 
    end;

%% ------------ 普通怪物击杀 --------------------
do_evt_(_Role, #a_room{status = ?adventure_status_doing, ext = MonPList},  #{evt_type := EvtType}, #{action := ?adventure_action_show}) when 
      EvtType =:= mon orelse EvtType =:= mon2 orelse EvtType =:= mon3 orelse EvtType =:= mon4 ->
    HpPer = case MonPList of 
        [{_, HpPer0}] -> HpPer0;
        _ -> 100 
    end,
    sys_conn:pack_send(20624, {HpPer}),
    ok;
do_evt_(Role = #role{power = Power, lev = Lev, m_adventure = MAdventure = #m_adventure{partner_id = PartnerId, id = Id}}, #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = MonPList0}, Evt = #{evt_type := EvtType, unit_id := UnitId}, Ext = #{action := ?adventure_action_do, ext := ExtList}) when
      EvtType =:= mon orelse EvtType =:= mon2 orelse EvtType =:= mon3 orelse EvtType =:= mon4 ->
    PId = list_util:keyfind(1, ExtList, PartnerId),
    IsAuto = list_util:keyfind(2, ExtList, 0),
    IsContinue = list_util:keyfind(3, ExtList, 0),
    case gen_fight_object(Role, PId) of 
        {false, Reason} ->
            {false, Reason};
        {true, FO} ->
            case unit_monster:gen_fight_objects(Lev, UnitId) of
                [] -> {false, ?T("怪物配置有问题")};
                [DefendList0] ->
                    DefPower = maps:get(power, Evt, 0),
                    MonPList = case MonPList0 of 
                        [{0,0}] -> [{0,1}];
                        _ -> MonPList0 
                    end,
                    {ok, CombatRole0} = role_convert:do(combat_role, Role),
                    {CombatRole, IsRobot} = 
                    case adventure_data:get_floor(Id) of 
                        #{auto_combat := 1} when IsAuto =:= 1 -> 
                            {CombatRole0#combat_role{is_offline = true, watching = 0}, 1};
                        _ ->
                            {CombatRole0, 0}
                    end,
                    OldRound = util:get(adventure_combat_round, 0),
                    put(adventure_combat_round, OldRound + 1),
                    put(adventure_combat_args, {Evt, Ext, IsAuto, IsContinue}),
                    ShowPanel = util:if_true(IsContinue =:= ?true, false, true),
                    #unit_data{name = TargetName, formation = {FormationType, FormationLev}} = unit_data:get(UnitId),
                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{mon, RoomId, EvtId}]}, attack_power => Power, defend_power => DefPower, target_role_name => TargetName, formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, FormationType, FormationLev}], combat_role => CombatRole, is_robot => IsRobot,
                        ext_args => [{is_show_panel, ShowPanel}], other_arge => [{room_id, RoomId}, {ext_list, ExtList}]},
                    DefendList = combat_lib:init_fight_object_hp(DefendList0, MonPList),
                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_ADVENTURE, [FO], [DefendList], Args) of
                        {false, Reason} -> 
                            {false, Reason};
                        {ok, ComPid} ->
                            put(adventure_is_combat, ComPid),
                            {pass, Role#role{m_adventure = MAdventure#m_adventure{partner_id = PId}}}
                    end 
            end
    end;

%% ------------ 随机事件处理(按理不会到这里的） --------------------
do_evt_(_Role, #a_room{status = ?adventure_status_idle, lock = ?true}, #{evt_type := rand_evt}, #{action := ?adventure_action_do}) ->
    {false, ?T("击败附近守卫后可探索该区域")};
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Room = #a_room{id = RoomId, status = ?adventure_status_doing}, #{evt_type := rand_evt, effect := Effect}, #{action := ?adventure_action_do}) ->
    {NewEvtId, _} = util:rand_list(Effect, 2),
    NewRoom = Room#a_room{evt_id = NewEvtId},
    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
    NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
    adventure:push_room([NewRoom]),
    {ok, NRole};

%% ----------------- 猜拳处理 -----------------------
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing}, #{evt_type := finger_guessing, effect := Effect, lose := LoseItems}, #{action := ?adventure_action_do, ext := ExtList}) ->
    SelVal = list_util:keyfind(1, ExtList, 1),
    CostVal = list_util:keyfind(2, ExtList, 1),
    Lose = lists:nth(CostVal, LoseItems),
%%    RetVal = util:rand(1, 3),
%%    Ret = if
%%        SelVal =:= RetVal -> 0; %% 平局
%%        SelVal =:= 1 andalso RetVal =:= 2 -> 1;
%%        SelVal =:= 2 andalso RetVal =:= 3 -> 1;
%%        SelVal =:= 3 andalso RetVal =:= 1 -> 1;
%%        true -> 2  %% 输了
%%    end,
    GuessingRate = adventure_data:get_const(guessing_reward),
    {Ret, _} = util:rand_list(GuessingRate, 2),
    RetVal = if
                 Ret =:= 1 andalso SelVal =:= 1 -> 2;
                 Ret =:= 1 andalso SelVal =:= 2 -> 3;
                 Ret =:= 1 andalso SelVal =:= 3 -> 1;
                 Ret =:= 2 andalso SelVal =:= 1 -> 3;
                 Ret =:= 2 andalso SelVal =:= 2 -> 1;
                 Ret =:= 2 andalso SelVal =:= 3 -> 2;
                 true -> SelVal      %%平手
             end,
    ItemRatio = list_util:keyfind(Ret, Effect, 0),
    GetItems = item_lib:ratio_items([Lose], ItemRatio),
    LossGL = format:val_to_loss([Lose], adventure),
    GL = format:val_to_gain(GetItems, adventure),
    AllGL = LossGL ++ GL,
    case role_gain:do(Role, AllGL) of 
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1} ->
            %% Msg = case Ret of 
            %%     1 -> color:msg(?T("好吧，这~ts归你了"), [{item, GetItems}]);
            %%     2 -> color:msg(?T("太可怜了，这~ts给你当路费吧"), [{item, GetItems}]);
            %%     _ -> color:msg(?T("赌注~ts还你，下次再来啊"), [{item, GetItems}]) 
            %% end,
            %% notice:alert(Msg),
            notice:alert(format:gain_text(LossGL, Role)),
            NewRoom = Room#a_room{status = ?adventure_status_finish},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NewBagList = item_lib:merge(GetItems, BagList),
            Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
            Role3 = role_trigger:fire([#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, #evt_adventure_finger_guessing{result = Ret}], Role2),
            NRole = adventure:room_finish(Role3, NewRoom),
            log:log_gain(AllGL, Role, NRole, ?log_adventure, util:fbin("猜拳处理:~w,room:~w,evt:~w,~w-~w", [Id, RoomId, EvtId, SelVal, RetVal])),
            adventure:log_save_task(NRole, finger_guessing, 1),
            sys_conn:pack_send(20621, {SelVal, RetVal, Ret, adventure:item_concat_to_cli(GetItems, [])}),
            adventure:push_base(NRole),
            {ok, NRole}
    end;

%% --------------------- 宝箱处理 -------------------------
do_evt_(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing}, EvtData = #{evt_type := box}, #{action := ?adventure_action_do, ext := ExtList}) ->
    IsAutoBuy = list_util:keyfind(1, ExtList, 0),
    {Items, RatioItems} = adventure:evt_drop(Role, EvtData),
    LoseItems = maps:get(lose, EvtData, []),
    LossGL = format:val_to_loss(LoseItems, adventure),
    GL = format:val_to_gain(Items, adventure),
    AllGL = LossGL ++ GL,
    case role_gain:do(Role, AllGL, #gain_loss_opts{is_auto_buy = IsAutoBuy, log_name = ?log_adventure}) of
        {false, #loss{msg = Msg}} ->
            {false, ?T("秘宝钥匙就藏在本层的某个角落噢")};
            %% {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1, GainOpts} ->
            CliItems = adventure:item_concat_to_cli(Items, []),
            sys_conn:pack_send(20630, {CliItems}),
            ?DEBUG("~ts宝箱奖励:room_id=~w, evt_id=~w, items=~w", [Role#role.name, RoomId, EvtId, Items]),
            NewRoom = Room#a_room{status = ?adventure_status_finish},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NewBagList = item_lib:merge(Items, BagList),
            Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
            Role3 = role_trigger:fire([#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, #evt_adventure_treasure_open{}, #evt_adventure_box{items = Items}], Role2),
            NRole = adventure:room_finish(Role3, NewRoom),
            log:log_gain(GainOpts, Role, NRole, ?log_adventure, util:fbin("打开宝箱:~w,room:~w,evt:~w", [Id, RoomId, EvtId])),
            adventure:log_save_task(NRole, box, 1),
            adventure:push_base(NRole),
            {ok, NRole}
    end;

%% --------------------- 宝箱2处理 -------------------------
do_evt_(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing}, EvtData = #{evt_type := freebox}, #{action := ?adventure_action_do, ext := _ExtList}) ->
    {Items, RatioItems} = adventure:evt_drop(Role, EvtData),
    AllGL = format:val_to_gain(Items, adventure),
    case role_gain:do(Role, AllGL) of 
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1} ->
            CliItems = adventure:item_concat_to_cli(Items, []),
            sys_conn:pack_send(20630, {CliItems}),
            ?DEBUG("~ts宝箱奖励:room_id=~w, evt_id=~w, items=~w", [Role#role.name, RoomId, EvtId, Items]),
            NewRoom = Room#a_room{status = ?adventure_status_finish},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NewBagList = item_lib:merge(Items, BagList),
            Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
            Role3 = role_trigger:fire([#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, #evt_adventure_treasure_open{}, #evt_adventure_box{items = Items}], Role2),
            NRole = adventure:room_finish(Role3, NewRoom),
            log:log_gain(AllGL, Role, NRole, ?log_adventure, util:fbin("打开宝箱:~w,room:~w,evt:~w", [Id, RoomId, EvtId])),
            adventure:log_save_task(NRole, freebox, 1),
            adventure:push_base(NRole),
            {ok, NRole}
    end;

%% --------------------- 特效处理 -------------------------
do_evt_(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing}, EvtData = #{evt_type := effect}, #{action := ?adventure_action_do}) ->
    {Items, RatioItems} = adventure:evt_drop(Role, EvtData),
    GL = format:val_to_gain(Items, #gain{flag = adventure, move_to = ?gain_move_to_bag}),
    case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of 
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1} ->
            NewRoom = Room#a_room{status = ?adventure_status_finish},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NewBagList = item_lib:merge(Items, BagList),
            Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
            Role3 = 
            case EvtData of 
                #{sec_type := 101} -> role_trigger:fire([#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, #evt_adventure_treasure_open{}], Role2);
                _ -> role_trigger:fire(#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, Role2) 
            end,
            NRole = adventure:room_finish(Role3, NewRoom),
            log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("特效操作:~w,room:~w,evt:~w", [Id, RoomId, EvtId])),
            adventure:log_save_task(NRole, effect, 1),
            adventure:push_base(NRole),
            %% notice:assets(GL),
            {ok, NRole}
    end;

%% --------------------- 神秘商人处理 -------------------------
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, shop_list = ShopList}}, Room = #a_room{id = RoomId, ext = RoomExt}, #{evt_type := shop, effect := [Group, N]}, #{action := ?adventure_action_show}) ->
    case lists:keyfind(shop, 1, RoomExt) of 
        {shop, 1, Ids} ->
            GoodList = [G || G = #{id := Id} <- ShopList, lists:member(Id, Ids)],
            sys_conn:pack_send(20631, {1, GoodList}),
            ok;
        _ ->
            N1 = length(ShopList),
            Fun = fun(I, {GoodListT, ShopListT}) ->
                        {Id,_} = rand_good(ShopListT, adventure_data:exch_group({Group,I})),
                        #{pay_type := PayType, pay_val := PayVal, bid := Bid, num := Num, discount := Discount, old_val := OldVal} = adventure_data:get_exch(Id),
                        GoodT = #{id=>I + N1, room_id => RoomId, exec_id => Id, pay_type=>PayType, pay_val=>PayVal, old_val=>OldVal, bid=>Bid, num=>Num, is_buy=>0, discount => Discount},
                        {[GoodT | GoodListT], [GoodT | ShopListT]}
                end,
            {GoodList, NewShopList} = lists:foldl(Fun, {[], ShopList}, lists:seq(1,N)),
            Ids = [Id || #{id := Id} <- GoodList],
            sys_conn:pack_send(20631, {1, GoodList}),
            NewRoom = Room#a_room{ext = [{shop, 1, Ids}]},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, shop_list = NewShopList}},
            {ok, NRole}
    end;
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, shop_list = ShopList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = [{shop, Ver, Ids}]}, #{evt_type := shop}, #{action := ?adventure_action_do, ext := ExtList}) ->
    SelId = list_util:keyfind(1, ExtList, 1),
    case maps_util:keyfind(ShopList, id, SelId) of 
        {ok, D = #{is_buy := 0, pay_type := PayType, pay_val := PayVal, bid := Bid, num := Num}} ->
            GL0 = format:val_to_loss([{PayType, PayVal}], adventure),
            GL1 = format:val_to_gain([{Bid, Num}], adventure),
            GL = GL0 ++ GL1,
            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of 
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NewD = D#{is_buy := 1},
                    NewShopList = [NewD | maps_util:keydelete(ShopList, id, SelId)],
                    GoodList = [G || G = #{id := Id} <- NewShopList, lists:member(Id, Ids)],
                    {Status, NewPassNum} = case [1 || #{is_buy := 0} <- GoodList] of 
                         [] -> {?adventure_status_finish, PassNum + 1};
                         _ -> {?adventure_status_doing, PassNum} 
                    end,
                    sys_conn:pack_send(20631, {1, GoodList}),
                    NewRoom = Room#a_room{status = Status},
                    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                    NRole = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, pass_num = NewPassNum, shop_list = NewShopList}},
                    log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("神秘商人:room:~w,evt:~w,selid:~w", [RoomId, EvtId, SelId])),
                    adventure:log_save_task(NRole, shop, 1),
                    adventure:push_base(NRole),
                    NewRole = role_trigger:fire(#evt_adventure_trade_count{}, NRole),
                    {ok, NewRole}
            end;
        #{} ->
            {false, ?T("商品已购买")};
        _ ->
            {false, ?T("商品不存在")} 
    end;

%% --------------------- NPC处理 -------------------------
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = RoomExt}, #{evt_type := npc}, #{action := ?adventure_action_show}) ->
    case lists:keyfind(npc, 1, RoomExt) of 
        {npc, TalkId} ->
            sys_conn:pack_send(20627, {EvtId, TalkId}),
            ok;
        _ ->
            TalkId = util:rand_list(adventure_data:list_npc_talk(EvtId)),
            sys_conn:pack_send(20627, {EvtId, TalkId}),
            NewRoom = Room#a_room{ext = [{npc, TalkId} | RoomExt]},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
            {ok, NRole}
    end;
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = [{npc, TalkId}]}, #{evt_type := npc}, #{action := ?adventure_action_do, ext := ExtList}) ->
    SelNum = list_util:keyfind(1, ExtList, 1),
    case adventure_data:get_npc_talk({EvtId, TalkId, SelNum}) of 
        Data = #{} ->
            RewardRand = maps:get(reward_rand, Data, 0),
            {Items, NoticeMsg1} = case util:rand(1, 1000) > RewardRand of
                true -> {[], <<>>};
                _ ->
                    BaseItems = maps:get(base_items, Data, []),
                    DropIds = maps:get(drop_ids, Data, []),
                    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
                    {item_lib:merge(item_lib:to_cli_items2(DropItems), BaseItems), NoticeMsg}
            end,
            ?DEBUG("npc====~w Items:~w", [Data, Items]),
            GL = format:val_to_gain(Items, adventure),
            case role_gain:do(Role, GL) of 
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    case maps:get(notice_msg, Data, <<>>) of 
                        <<>> -> pass;
                        Msg ->
                            case adventure_data:get_const(notice_msg) >= util:rand(1, 1000) of 
                                true ->
                                    say:speak(Role, #{from => sys, channel => ?say_channel_world, len => 0, msg => Msg});
                                _ -> pass 
                            end
                    end,
                    put(adventure_notice_msg, NoticeMsg1),
                    CliItems = adventure:item_concat_to_cli(Items, []),
                    Tips = util:if_true(CliItems =:= [], tips2, tips),
                    sys_conn:pack_send(20628, {maps:get(Tips, Data, <<>>), CliItems}),
                    NewRoom = Room#a_room{status = ?adventure_status_finish},
                    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                    NewBagList = item_lib:merge(Items, BagList),
                    Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
                    Role3 = role_trigger:fire(#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, Role2),
                    NRole = adventure:room_finish(Role3, NewRoom),
                    log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("NPC互动:~w,room:~w,evt:~w,talkid:~w,selnum:~w", [Id, RoomId, EvtId, TalkId, SelNum])),
                    adventure:log_save_task(NRole, npc, 1),
                    adventure:push_base(NRole),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("选项不存在")}
    end;

%% --------------------- NPC2处理 -------------------------
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = RoomExt}, #{evt_type := npc2}, #{action := ?adventure_action_show}) ->
    case lists:keyfind(npc, 1, RoomExt) of 
        {npc, TalkId} ->
            sys_conn:pack_send(20627, {EvtId, TalkId}),
            ok;
        _ ->
            TalkId = util:rand_list(adventure_data:list_npc_talk(EvtId)),
            sys_conn:pack_send(20627, {EvtId, TalkId}),
            NewRoom = Room#a_room{ext = [{npc, TalkId} | RoomExt]},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
            {ok, NRole}
    end;
do_evt_(Role = #role{power = Power, m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = [{npc, TalkId}]}, Evt = #{evt_type := npc2}, #{action := ?adventure_action_do, ext := ExtList}) ->
    SelNum = list_util:keyfind(1, ExtList, 1),
    case adventure_data:get_npc_talk({EvtId, TalkId, SelNum}) of 
        Data = #{unit_id := UnitId} when UnitId > 0 ->
            DefPower = maps:get(power, Evt, 0),
            Args = #{on_role_combat_end => {?MODULE, combat_over, [{npc2, RoomId, EvtId, Data}]}, attack_power => Power, defend_power => DefPower, atk_add_attr => buff_attr(Role)},
            case combat_lib:start_mon_combat(Role, ?COMBAT_TYPE_ADVENTURE, UnitId, Args) of
                {false, Reason} -> 
                    {false, Reason};
                {ok, _ComPid} ->
                    notice:alert(maps:get(tips, Data, <<>>)),
                    NewRoom = Room#a_room{status = ?adventure_status_finish},
                    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                    Role2 = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, pass_num = PassNum + 1}},
                    Role3 = role_trigger:fire(#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, Role2),
                    NRole = adventure:room_finish(Role3, NewRoom),
                    adventure:log_save_task(NRole, npc2, 1),
                    adventure:push_base(NRole),
                    {pass, NRole}
            end;
        Data = #{} ->
            RewardRand = maps:get(reward_rand, Data, 0),
            {Items, NoticeMsg1} = case util:rand(1, 1000) > RewardRand of
                true -> {[], <<>>};
                _ ->
                    BaseItems = maps:get(base_items, Data, []),
                    DropIds = maps:get(drop_ids, Data, []),
                    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
                    {item_lib:merge(item_lib:to_cli_items2(DropItems), BaseItems), NoticeMsg}
            end,
            ?DEBUG("npc====~w Items:~w", [Data, Items]),
            Lose = maps:get(lose, Data, []),
            GL0 = format:val_to_loss(Lose, adventure),
            GL1 = format:val_to_gain(Items, adventure),
            GL = GL0 ++ GL1,
            case role_gain:do(Role, GL) of 
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    case maps:get(notice_msg, Data, <<>>) of 
                        <<>> -> pass;
                        Msg ->
                            case adventure_data:get_const(notice_msg) >= util:rand(1, 1000) of 
                                true ->
                                    say:speak(Role, #{from => sys, channel => ?say_channel_world, len => 0, msg => Msg});
                                _ -> pass 
                            end
                    end,
                    put(adventure_notice_msg, NoticeMsg1),
                    CliItems = adventure:item_concat_to_cli(Items, []),
                    Tips = util:if_true(CliItems =:= [], tips2, tips),
                    sys_conn:pack_send(20628, {maps:get(Tips, Data, <<>>), CliItems}),
                    NewRoom = Room#a_room{status = ?adventure_status_finish},
                    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                    NewBagList = item_lib:merge(Items, BagList),
                    Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
                    Role3 = role_trigger:fire(#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, Role2),
                    NRole = adventure:room_finish(Role3, NewRoom),
                    log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("NPC2互动:~w,room:~w,evt:~w,talkid:~w,selnum:~w", [Id, RoomId, EvtId, TalkId, SelNum])),
                    adventure:log_save_task(NRole, npc2, 1),
                    adventure:push_base(NRole),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("选项不存在")}
    end;

%% --------------------- BUFF处理 -------------------------
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, buff_list = BuffList, pass_num = PassNum}}, Room = #a_room{id = RoomId, status = ?adventure_status_doing, ext = RoomExt}, #{evt_type := buff, effect := Effects}, #{action := ?adventure_action_do}) ->
    {BuffId, _Rand} = util:rand_list(Effects, 2),
    #buff_data{name = BuffName} = buff_data:get_buff(BuffId),
    notice:alert(util:fbin(?T("获取BUFF:~ts"), [BuffName])),
    Num = list_util:keyfind(BuffId, BuffList, 0) + 1,
    NewBuffList = lists:keystore(BuffId, 1, BuffList, {BuffId, Num}),
    NewRoom = Room#a_room{ext = [{buff, BuffId} | RoomExt], status = ?adventure_status_finish},
    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
    Role1 = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, buff_list = NewBuffList, pass_num = PassNum + 1}},
    NRole = adventure:room_finish(Role1, NewRoom),
    adventure:push_buff(NRole),
    {ok, NRole};

%% --------------------- 技能处理 -------------------------
do_evt_(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, skill_list = SkillList, pass_num = PassNum}}, Room = #a_room{id = RoomId, status = ?adventure_status_doing, ext = RoomExt}, #{evt_type := skill, effect := Effects}, #{action := ?adventure_action_do}) ->
    {SId, _Rand} = util:rand_list(Effects, 2),
    #{name := SName} = adventure_data:get_skill(SId),
    notice:alert(util:fbin(?T("获得祝福【~ts】"), [SName])),
    sys_conn:pack_send(20625, {RoomId, SId}),
    Num = list_util:keyfind(SId, SkillList, 0) + 1,
    NewSkillList = lists:keystore(SId, 1, SkillList, {SId, Num}),
    NewRoom = Room#a_room{ext = [{skill, SId} | RoomExt], status = ?adventure_status_finish},
    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
    Role1 = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, skill_list = NewSkillList, pass_num = PassNum + 1}},
    NRole = adventure:room_finish(Role1, NewRoom),
    adventure:push_skill(NRole),
    {ok, NRole};

%% --------------------- 答题处理 -------------------------
do_evt_(Role = #role{lev = RoleLev, m_adventure = MAdventure = #m_adventure{room_list = RoomList}}, Room = #a_room{id = RoomId, status = ?adventure_status_doing, ext = RoomExt}, EvtData = #{evt_type := answer}, #{action := ?adventure_action_show}) ->
    case lists:keyfind(answer, 1, RoomExt) of 
        {answer, N, Right, Ids} -> 
            {NowItems, MaxItems, _} = answer_reward(EvtData, Right + 1, length(Ids)),
            sys_conn:pack_send(20623, {0, 0, 0, N, length(Ids), lists:nth(N, Ids), <<>>, NowItems, MaxItems, []}),
            ok;
        _ ->
            Ids = rand_answer(RoleLev, 3, []),
            {NowItems, MaxItems, _} = answer_reward(EvtData, 1, length(Ids)),
            sys_conn:pack_send(20623, {0, 0, 0, 1, length(Ids), lists:nth(1, Ids), <<>>, NowItems, MaxItems, []}),
            NewRoom = Room#a_room{ext = [{answer, 1, 0, Ids} | RoomExt]},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
            {ok, NRole}
    end;

do_evt_(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{id = Id, room_list = RoomList, bag_list = BagList, pass_num = PassNum}}, Room = #a_room{id = RoomId, evt_id = EvtId, status = ?adventure_status_doing, ext = RoomExt}, EvtData = #{evt_type := answer}, #{action := ?adventure_action_do, ext := ExtList}) ->
    SelVal = list_util:keyfind(1, ExtList, 1),
    case lists:keyfind(answer, 1, RoomExt) of
        {answer, N, Right, Ids} ->
            QBid = lists:nth(N, Ids),
            Max = length(Ids),
            {Flag, Ret, NewN, NewRight, RightRet} = case adventure_data:get_answer(QBid) of
                 #{result := SelVal} when N  >= Max -> {stop, 1, N, Right + 1, SelVal};
                 #{result := Result} when N  >= Max -> {stop, 2, N, Right, Result};
                 #{result := SelVal} -> {next, 1, N + 1, Right + 1, SelVal};
                 #{result := Result} -> {next, 2, N + 1, Right, Result}
            end,
            case Flag of
                next ->
                    {NowItems, MaxItems, _} = answer_reward(EvtData, NewRight + 1, length(Ids)),
                    sys_conn:pack_send(20623, {Ret, SelVal, RightRet, NewN, Max, lists:nth(NewN, Ids), <<>>, NowItems, MaxItems, []}),
                    NewRoom = Room#a_room{ext = lists:keyreplace(answer, 1, RoomExt, {answer, NewN, NewRight, Ids})},
                    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                    NRole = Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList}},
                    {ok, NRole};
                stop ->
                    {_NowItems, _MaxItems, NewEvtData} = answer_reward(EvtData, NewRight, length(Ids)),
                    {Items, _RatioItems} = adventure:evt_drop(Role, NewEvtData),
                    GL = format:val_to_gain(Items, adventure),
                    Msg = case NewRight of
                        0 -> ?T("运气真是不好呢~");
                        1 -> ?T("才对了一道，有点可惜啦~");
                        2 -> ?T("还差一道就能全对啦，加油！");
                        _ -> ?T("丶(*＾ワ＾*)ノ完全正确！！！")
                    end,
                    CliItems = adventure:item_concat_to_cli(Items, []),
                    ?DEBUG("~ts room_id=~w, evt:~w items=~w", [Role#role.name, RoomId, EvtId, Items]),
                    sys_conn:pack_send(20623, {Ret, SelVal, RightRet, NewN, Max, 0, Msg, [], [], CliItems}),
                    {ok, Role1, _} = role_gain:do_mail(Role, GL, ?T("神界冒险答题"), ?T("你的背包已满,奖励通过邮件发放，请注意查收"), ?mail_remark_adventure),
                    NewRoom = Room#a_room{ext = lists:keyreplace(answer, 1, RoomExt, {answer, NewN, NewRight, Ids}), status = ?adventure_status_finish},
                    NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
                    NewBagList = item_lib:merge(Items, BagList),
                    Role2 = Role1#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, bag_list = NewBagList, pass_num = PassNum + 1}},
                    Role3 = case Max =:= NewRight of
                                true ->
                                    role_trigger:fire([#evt_adventure_answer_all_right{}, #evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}], Role2);
                                false ->
                                    role_trigger:fire(#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, Role2)
                            end,
                    NRole = adventure:room_finish(Role3, NewRoom),
                    log:log_gain(GL, Role, NRole, ?log_adventure, util:fbin("答题:~w,room:~w,evt:~w,~w/~w", [Id, RoomId, EvtId, NewRight, Max])),
                    adventure:log_save_task(NRole, answer, 1),
                    adventure:push_base(NRole),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("查找不到题目信息")}
    end;

do_evt_(_Role, _Room, _EvtData, _Args = #{action := ?adventure_action_show}) ->
    ?DEBUG("角色[~ts]查看房间[~w]事件[~w]失败~w", [_Role#role.name, _Room, _EvtData, _Args]),
    ok;

do_evt_(_Role, _Room = #a_room{status = ?adventure_status_finish}, _EvtData, _Args) ->
    ?DEBUG("角色[~ts]操作房间[~w]事件[~w]失败~w", [_Role#role.name, _Room, _EvtData, _Args]),
    {false, ?T("已通关"), 2};

do_evt_(Role, Room, EvtData, Args) ->
    ?ERR("角色[~ts]操作房间[~w]事件[~w]失败~w", [Role#role.name, Room, EvtData, Args]),
    {false, ?T("操作失败")}.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
%% npc2
combat_over(Role = #role{m_adventure = MAdventure = #m_adventure{id = Id, bag_list = BagList, plist = Plist}}, #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = AStat}, Combat, {npc2, RoomId, EvtId, Data}) ->
    NewPList = sync_partner_hp(AStat, Plist),
    EvtData = adventure_data:get_evt(EvtId),
    BaseItems = maps:get(base_items, Data, []),
    DropIds = maps:get(drop_ids, Data, []),
    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    AllItems = item_lib:merge(item_lib:to_cli_items2(DropItems), BaseItems),
    NewBagList = item_lib:merge(AllItems, BagList),
    Role1 = auto_select_partner(Role#role{m_adventure = MAdventure#m_adventure{bag_list = NewBagList, plist = NewPList}}),
    {ok, NRole, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, AllItems, ?log_adventure, util:fbin("冒险通关~w=~w,evt_id:~w,evt_type:~w", [Id, RoomId, EvtId, maps:get(evt_type, EvtData, undefined)])),
    drop_lib:drop_notice(NoticeMsg),
    adventure:push_partners(NRole),
    {ok, NRole, RewardItems};
%% 其它事件处理
combat_over(Role = #role{m_adventure = MAdventure = #m_adventure{room_list = RoomList, plist = Plist, bag_list = BagList, pass_num = PassNum, id = Id, kill_mon = KillMon}}, #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = AStat, b_stat_info = BStat, hurt_statistics = HurtStatistics}, Combat = #combat{other_arge = OtherArge, target_role_name = TargetName}, {EvtType, RoomId, EvtId}) ->
    case lists:keyfind(RoomId, #a_room.id, RoomList) of 
        Room = #a_room{evt_id = EvtId, status = ?adventure_status_doing, ext = Ext} ->
            case adventure_data:get_floor(Id) of 
                _ when EvtType =:= boss -> notice:alert(?T("挑战成功，下一层入口出现啦"));
                #{auto_combat := 1} -> notice:alert(?T("挑战成功，已自动探索无守卫区域"));
                _ -> notice:alert(?T("挑战成功，可探索无守卫区域")) 
            end,
            NewPList = sync_partner_hp(AStat, Plist),
            MonPList = sync_mon_hp(BStat, Ext),
            EvtData = adventure_data:get_evt(EvtId),
            PartnerBids = [BidT || #{object_bid := BidT} <- AStat],
            {Items, _RatioItems} = adventure:evt_drop(Role, EvtData),
            NewBagList = item_lib:merge(Items, BagList),
            NewRoom = Room#a_room{status = ?adventure_status_finish, ext = MonPList},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            Role1 = auto_select_partner(Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, plist = NewPList, bag_list = NewBagList, pass_num = PassNum + 1, kill_mon = KillMon + 1}}),
            Role2 = check_pass(Role1, NewRoom),
            {ok, Role3, RewardItems} = drop_lib:gain_combat_drop(Role2, Combat, ?COMBAT_RESULT_WIN, Items, ?log_adventure, util:fbin("冒险通关~w=~w,evt_id:~w,evt_type:~w", [Id, RoomId, EvtId, maps:get(evt_type, EvtData, undefined)])),
            Role4 = case EvtType of
                        mon ->
                            role_trigger:fire([#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, #evt_adventure_kill_mon{}, #evt_adventure_use_partner{bids = PartnerBids}], Role3);
                        _ -> 
                            role_trigger:fire([#evt_adventure_room_finish{evt_id = EvtId, room_id = RoomId}, #evt_adventure_use_partner{bids = PartnerBids}], Role3)
                    end,
            NRole = adventure:room_finish(Role4, NewRoom),
            adventure:log_save_task(NRole, EvtType, 1),
            adventure:push_base(NRole),
            adventure:push_partners(NRole),
            adventure:push_round_reward(NRole),
            drop_lib:drop_notice(erase(adventure_notice_msg)),
            {_, _, _, IsContinue} = util:get(adventure_combat_args, {#{}, #{}, 0, 0}),
            ?DEBUG("战斗胜利:~w evt:~w==~w reward=~w", [RoomId, EvtId, maps:get(unit_id, EvtData, 0), RewardItems]),
            NewRole =
            case lists:member(EvtType, [boss, mon]) of
                true ->
                    role_trigger:fire([#evt_adventure_boss_fight_count{}], NRole);
                _ ->
                    NRole
            end,
            case RewardItems of
                [] ->
                    combat_end:send_combat_end_with_no_window(NewRole, ?COMBAT_TYPE_ADVENTURE),
                    put(adventure_is_combat, 0),
                    {ok, NewRole, #{is_show_panel => 2}};
                _ ->
                    case IsContinue =:= ?true of
                        true ->
                            AllEndHp = lists:sum([Hp || #{hp := Hp} <- AStat]),
                            AllEndMaxHp = lists:sum([HpMax || #{hp_max := HpMax} <- AStat]),
                            HpRio = round(AllEndHp / AllEndMaxHp * 1000),
                            AdvRoomId = list_util:keyfind(room_id, OtherArge, 0),
                            AdvExtList = list_util:keyfind(ext_list, OtherArge, []),
                            sys_conn:pack_send(20006, {?COMBAT_RESULT_WIN, combat_end:gen_cli_items(RewardItems, []), ?true, 0, 0, ?COMBAT_TYPE_ADVENTURE, TargetName, HurtStatistics, HpRio, AdvRoomId, AdvExtList}),
                            put(adventure_is_combat, 0),
                            {ok, NewRole};
                        _ ->
                            put(adventure_is_combat, 0),
                            {ok, NewRole, RewardItems}
                    end
            end;
        _D ->
            ?ERR("角色[~ts]挑战房间[~w]事件[~w]后数据更新了:~w", [Role#role.name, RoomId, EvtId, _D]),
            EvtData = adventure_data:get_evt(EvtId),
            {Items, _RatioItems} = adventure:evt_drop(Role, EvtData),
            {_, _, _, IsContinue} = util:get(adventure_combat_args, {#{}, #{}, 0, 0}),
            {ok, NRole, RewardItems} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_WIN, Items, ?log_adventure, util:fbin("冒险通关~w=~w,evt_id:~w,evt_type:~w", [Id, RoomId, EvtId, maps:get(evt_type, EvtData, undefined)])),
            case RewardItems of 
                [] ->
                    combat_end:send_combat_end_with_no_window(NRole, ?COMBAT_TYPE_ADVENTURE),
                    put(adventure_is_combat, 0),
                    {ok, NRole, #{is_show_panel => 2}};
                _ ->
                    case IsContinue =:= ?true of
                        true ->
                            AllEndHp = lists:sum([Hp || #{hp := Hp} <- AStat]),
                            AllEndMaxHp = lists:sum([HpMax || #{hp_max := HpMax} <- AStat]),
                            HpRio = round(AllEndHp / AllEndMaxHp * 1000),
                            AdvRoomId = list_util:keyfind(room_id, OtherArge, 0),
                            AdvExtList = list_util:keyfind(ext_list, OtherArge, []),
                            sys_conn:pack_send(20006, {?COMBAT_RESULT_WIN, combat_end:gen_cli_items(RewardItems, []), ?true, 0, 0, ?COMBAT_TYPE_ADVENTURE, TargetName, HurtStatistics, HpRio, AdvRoomId, AdvExtList}),
                            put(adventure_is_combat, 0),
                            {ok, NRole};
                        _ ->
                            put(adventure_is_combat, 0),
                            {ok, NRole, RewardItems}
                    end
            end
    end;
combat_over(Role = #role{combat_type_list = CList,m_adventure = MAdventure = #m_adventure{end_time = EndTime, room_list = RoomList, plist = Plist}},  #combat_result{a_stat_info = AStat, b_stat_info = BStat, hurt_statistics = HurtStatistics}, _Combat = #combat{other_arge = OtherArge, target_role_name = TargetName}, {_EvtType, RoomId, EvtId}) ->
    case lists:keyfind(RoomId, #a_room.id, RoomList) of 
        Room = #a_room{evt_id = EvtId, status = ?adventure_status_doing, ext = Ext} ->
            NewPList = sync_partner_hp(AStat, Plist),
            MonPList = sync_mon_hp(BStat, Ext),
            NewRoom = Room#a_room{ext = MonPList},
            NewRoomList = lists:keyreplace(RoomId, #a_room.id, RoomList, NewRoom),
            NRole = auto_select_partner(Role#role{m_adventure = MAdventure#m_adventure{room_list = NewRoomList, plist = NewPList}}),
            {Evt, Args, IsAuto, IsContinue} = util:get(adventure_combat_args, {#{}, #{}, 0, 0}),
            case  IsContinue =:= ?true andalso IsAuto =:= ?true andalso util:get(adventure_combat_round, 0) < adventure_data:get_const(adventure_combat_round) andalso date:unixtime() < EndTime andalso cal_partner_hp(AStat) > adventure_data:get_const(partner_hp_pro) of
                true ->
                    case do_evt_(NRole, NewRoom, Evt, Args) of
                        {pass, NewRole} ->
                            {ok, NewRole, #{is_show_panel => 2}};   %% 2：设置战斗模块不发送20006结算协议
                        _ ->
                            ok
                    end;
                _ ->
                    case IsContinue =:= ?true of
                        true ->
                            put(adventure_is_combat, 0),
                            adventure:push_base(NRole),
                            adventure:push_partners(NRole),
                            AllEndHp = lists:sum([Hp || #{hp := Hp} <- AStat]),
                            AllEndMaxHp = lists:sum([HpMax || #{hp_max := HpMax} <- AStat]),
                            HpRio = round(AllEndHp / AllEndMaxHp * 1000),
                            AdvRoomId = list_util:keyfind(room_id, OtherArge, 0),
                            AdvExtList = list_util:keyfind(ext_list, OtherArge, []),
                            sys_conn:pack_send(20006, {?COMBAT_RESULT_LOSE, [], ?true, 0, 0, ?COMBAT_TYPE_ADVENTURE, TargetName, HurtStatistics, HpRio, AdvRoomId, AdvExtList}),
                            {ok, NRole, #{is_show_panel => 2}};
                        _ ->
                            put(adventure_is_combat, 0),
                            adventure:push_base(NRole),
                            adventure:push_partners(NRole),
                            {ok, NRole}
                    end
            end;
        _ ->
            ok 
    end;
combat_over(_Role, _CombatResult, _Combat, _Args) ->
    ok.

%% 计算英雄剩余血量
cal_partner_hp(AStat) ->
    do_cal_partner_hp(AStat, [0, 0]).

do_cal_partner_hp([], [HpAll, HpMaxAll]) ->
    util:ceil(HpAll * 100 / HpMaxAll);
do_cal_partner_hp([#{hp := Hp, hp_max := HpMax} | T], [HpAll, HpMaxAll]) ->
    do_cal_partner_hp(T, [HpAll + Hp, HpMaxAll + HpMax]).

%% 自动选择下一个伙伴
auto_select_partner(Role = #role{m_adventure = MAdventure = #m_adventure{partner_id = PartnerId, plist = PList}}) ->
    case lists:keyfind(PartnerId, #partner.id, PList) of
        #partner{all_attr = #attr{hp = 0}} ->
            case [P || P = #partner{all_attr = #attr{hp = Hp}} <- PList, Hp > 0] of 
                [#partner{id = PId} | _] -> Role#role{m_adventure = MAdventure#m_adventure{partner_id = PId}};
                _ -> Role 
            end;
        _ -> Role 
    end.

%% 同步伙伴气血
sync_partner_hp([], Plist) ->
    Plist;
sync_partner_hp([#{object_id := PId, hp := Hp} | T], Plist) ->
    case lists:keyfind(PId, #partner.id, Plist) of 
        P = #partner{all_attr = Attr} ->
            NewP = P#partner{all_attr = Attr#attr{hp = Hp}},
            NewPlist = lists:keyreplace(PId, #partner.id, Plist, NewP),
            sync_partner_hp(T, NewPlist);
        _ -> 
            sync_partner_hp(T, Plist) 
    end.

%% 同步怪物血量
sync_mon_hp([], HpList) ->
    HpList;
sync_mon_hp([#{object_id := PId, hp := Hp, hp_max := HpMax} | T], HpList) ->
    NewHpList = lists:keystore(PId, 1, HpList, {PId, util:ceil(Hp * 100 / HpMax)}),
    sync_mon_hp(T, NewHpList).

%% @doc 层通关检查
check_pass(Role = #role{m_adventure = MAdventure = #m_adventure{boss_room = BossRoom, id = Id, pass_id = PassId}}, #a_room{id = BossRoom}) ->
    Role#role{m_adventure = MAdventure#m_adventure{pass_id = max(Id, PassId), is_kill_boss = ?true}};
check_pass(Role, _Room) ->
    Role.

%% 获取答题奖励
answer_reward(EvtData = #{effect := Effects}, N, Max) ->
    MaxItems = 
    case lists:keyfind(Max, 1, Effects) of 
        {Max, Items1, _DropIds1, BagItems1, _BagDropIds1} -> item_lib:merge(Items1, BagItems1);
        {Max, Items1, _DropIds1} -> Items1;
        _ -> []
    end,
    case lists:keyfind(N, 1, Effects) of 
        {N, Items2, DropIds2, _BagItems2, _BagDropIds2} -> 
            {Items2, MaxItems, maps:merge(EvtData, #{base_items => Items2, drop_ids => DropIds2})};
        {N, Items2, DropIds2} -> 
            {Items2, MaxItems, maps:merge(EvtData, #{base_items => Items2, drop_ids => DropIds2})};
        _ ->
            {[], MaxItems, maps:merge(EvtData, #{base_items => [], drop_ids => []})} 
    end.

%% @获取战斗伙伴
gen_fight_object(Role = #role{m_adventure = #m_adventure{plist = PList}}, PId) ->
    case lists:keyfind(PId, #partner.id, PList) of 
        #partner{all_attr = #attr{hp = 0}} ->
            {false, ?T("伙伴已死亡")};
        Partner = #partner{all_attr = #attr{hp = Hp}} ->
            FO1 = partner_lib:gen_fight_object(Role, Partner, true),
            BuffAttr = buff_attr(Role),
            FO = combat_lib:add_base_attr(FO1#fight_object{pos = 5, hp = Hp}, BuffAttr),
            {true, FO};
        _ ->
            {false, ?T("伙伴不存在")} 
    end.

%% @doc 获取BUFF属性数据
-spec buff_attr(#role{}) -> [].
buff_attr(Role = #role{m_adventure = #m_adventure{buff_list = BuffList}}) ->
    HolidayBuffList = util:if_true(adventure:is_open_holiday(Role) =:= 1, [{?adventure_holiday_buff, 1}], []),
    AllBuffList = BuffList ++ HolidayBuffList,
    role_buff:sum_buff_attr(AllBuffList).

%% 随机答题
rand_answer(_RoleLev, 0, L) ->
    L;
rand_answer(RoleLev, N, L) ->
    {Type, _Rand} = util:rand_list(adventure_data:list_answer_type(), 2),
    RandList1 = adventure_data:list_answer(Type),
    RandList = case [{RandId, LimitLev} || {RandId, LimitLev} <- RandList1, RoleLev >= LimitLev andalso not lists:member(RandId, L)] of
                   RandListT = [_ | _] -> RandListT;
                   _ -> RandList1
               end,
    {Id, _} = util:rand_list(RandList),
    rand_answer(RoleLev, N - 1, [Id | L]).
