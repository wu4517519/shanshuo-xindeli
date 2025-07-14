%%----------------------------------------------------
%% 特权
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(privilege).
-export([
    init/0
    ,login/1
    ,ready/1
    ,push/1
    ,push_gift/1
    ,check/1
    ,activate/2
    ,is_effect/2
    ,is_charge_privilege/2
    ,fire/2
    ,buy/2
    ,gm_set_time/4
    ,gm_fire/2
]).
-include("common.hrl").
-include("role.hrl").
-include("privilege.hrl").
-include("item.hrl").
-include("timer.hrl").
-include("log.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("trigger.hrl").

%% @doc GM激活 不处理触发
-spec gm_fire(#role{}, map()) -> {ok, #role{}}.
gm_fire(Role = #role{lev = RLev, m_privilege = #m_privilege{gift = GiftL}}, Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}) ->
    Now = date:unixtime(),
    case privilege_data:charge(PackageId) of
        GiftId when is_integer(GiftId) ->
            case lists:keyfind(GiftId, #privilege_gift.id, GiftL) of
                false ->
                    case privilege_data:get(GiftId) of
                        Data = #privilege_data{pay_type = ?privilege_buy_rmb} ->
                            Reward = privilege_data:gift_reward({GiftId, RLev}),
                            Gain = format:val_to_gain(Reward, privilege),
                            case role_gain:do_notice(Role, Gain) of
                                {false, _} ->
                                    ?ERR("~w领取特权礼包~w失败", [Role#role.name, GiftId]),
                                    {ok, Role};
                                {ok, Role1= #role{m_privilege = MPrivilege}} ->
                                    ExpireTime = calc_expire_time(Data, Now),
                                    NewGift = #privilege_gift{id = GiftId, buy_time = Now, expire_time = ExpireTime, status = 1},
                                    NewGiftL = lists:keystore(GiftId, #privilege_gift.id, GiftL, NewGift),
                                    Role2 = Role1#role{m_privilege = MPrivilege#m_privilege{gift = NewGiftL}},
                                    NewRole = sprite_hatch:fire(Role2),
                                    push_gift(NewRole),
                                    log:log_gain(Gain, Role, NewRole, ?LS("特权礼包"), util:fbin("特权礼包:~w", [GiftId])),
                                    {ok, set_timer(NewRole, NewGift)}
                            end
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("特权礼包"), util:fbin("特权礼包充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% GM命令
gm_set_time(Role = #role{m_privilege = MPrivilege = #m_privilege{gift = Gift}}, Id, Time, 1) ->
    case lists:keyfind(Id, #privilege_gift.id, Gift) of
        PG = #privilege_gift{} ->
            NewPG = PG#privilege_gift{expire_time = date:unixtime() + Time},
            NewGift = lists:keystore(Id, #privilege_gift.id, Gift, NewPG),
            NRole = Role#role{m_privilege = MPrivilege#m_privilege{gift = NewGift}},
            push_gift(NRole),
            OverRole = overdue(NRole),
            set_timer(OverRole);
        _ ->
            notice:alert(?T("未激活该特权礼包")),
            Role
    end;
gm_set_time(Role = #role{m_privilege = MPrivilege = #m_privilege{list = List}}, Id, Time, _) ->
    case lists:keyfind(Id, #privilege.id, List) of
        P = #privilege{} ->
            NewP = P#privilege{expire_time = date:unixtime() + Time},
            NewList = lists:keystore(Id, #privilege.id, List, NewP),
            NRole = Role#role{m_privilege = MPrivilege#m_privilege{list = NewList}},
            OverRole = overdue(NRole),
            set_timer(OverRole);
        _ ->
            notice:alert(?T("未激活该特权")),
            Role
    end.

%% @doc 初始化
-spec init() -> #m_privilege{}.
init() -> #m_privilege{}.

-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    OverRole = overdue(Role),
    {ok, set_timer(OverRole)}.

%% @doc 上线处理
ready(Role) ->
    push(Role),
    ok.

%% @doc 推送特权情况
-spec push(#role{}) -> ok.
push(#role{m_privilege = #m_privilege{list = List}}) ->
    AllPrivilege = [?privilege_fast_combat, ?privilege_shipping_purple, ?privilege_shipping_orange, ?privilege_element_temple, ?privilege_sprite_hatch],
    Fun = fun(Id, Acc) ->
            case lists:keyfind(Id, #privilege.id, List) of
                #privilege{expire_time = ExpireTime} -> [{Id, ?true, ExpireTime}| Acc];
                _ -> [{Id, ?false, 0}| Acc]
            end
        end,
    CliL = lists:foldr(Fun, [], AllPrivilege),
    sys_conn:pack_send(24500, {CliL}),
    ok.

-spec activate(#role{}, pos_integer()) -> ok | {ok, #role{}} | {false, binary()}.
activate(Role = #role{m_privilege = MPrivilege = #m_privilege{list = List}}, Bid) ->
    Now = date:unixtime(),
    case privilege_data:get_privilege(Bid) of
        Data when is_map(Data) ->
            case lists:keyfind(Bid, #privilege.id, List) of
                false ->
                    EndTime = calc_expire_time(Data, Now),
                    NewPrivileg = #privilege{id = Bid, expire_time = EndTime},
                    NewList = lists:keystore(Bid, #privilege.id, List, NewPrivileg),
                    NRole = Role#role{m_privilege = MPrivilege#m_privilege{list = NewList}},
                    NewRole = set_timer(NRole, NewPrivileg),
                    push(NewRole),
                    if
                        Bid =:= 1 -> dungeon:push_base(NewRole);
                        Bid =:= 4 -> element_temple:push_combat_num(NewRole);
                        true -> skip
                    end,
                    {ok, NewRole};
                #privilege{expire_time = ExpireTime} ->
                    EndTime = calc_expire_time(Data, ExpireTime),
                    NewPrivileg = #privilege{id = Bid, expire_time = EndTime},
                    NewList = lists:keystore(Bid, #privilege.id, List, NewPrivileg),
                    NRole = Role#role{m_privilege = MPrivilege#m_privilege{list = NewList}},
                    NewRole = set_timer(NRole, NewPrivileg),
                    push(NewRole),
                    if
                        Bid =:= 1 -> dungeon:push_base(NewRole);
                        Bid =:= 4 -> element_temple:push_combat_num(NewRole);
                        true -> skip
                    end,
                    {ok, NewRole}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的特权Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的特权")}
    end.

calc_expire_time(Data = #{expire_type := ExpireType}, Now) ->
    if
        ExpireType =:= ?item_expire_null -> 0;
        true ->
            ExpireTime = maps:get(expire_time, Data, 0),
            Now + ?day_s(ExpireTime)
    end;
calc_expire_time(#privilege_data{limit_type = LimitType, limit_day = LimitDay}, Now) ->
    if
        LimitType =:= ?privilege_limit_forever -> 0;
        LimitType =:= ?privilege_limit_day andalso LimitDay =/= 0 -> Now + ?day_s(LimitDay);
        true -> Now + ?day_s(30)
    end.

%% @doc 激活
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{lev = RLev, m_privilege = #m_privilege{gift = GiftL}}, Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}) ->
    Now = date:unixtime(),
    case privilege_data:charge(PackageId) of
        GiftId when is_integer(GiftId) ->
            case lists:keyfind(GiftId, #privilege_gift.id, GiftL) of
                false ->
                    case privilege_data:get(GiftId) of
                        Data = #privilege_data{pay_type = ?privilege_buy_rmb} ->
                            Reward = privilege_data:gift_reward({GiftId, RLev}),
                            Gain = format:val_to_gain(Reward, privilege),
                            case role_gain:do_notice(Role, Gain) of
                                {false, _G} ->
                                    ?ERR("~w领取特权礼包~w失败 :~w", [Role#role.name, GiftId, _G]),
                                    {ok, Role};
                                {ok, Role1= #role{m_privilege = MPrivilege}} ->
                                    ExpireTime = calc_expire_time(Data, Now),
                                    NewGift = #privilege_gift{id = GiftId, buy_time = Now, expire_time = ExpireTime, status = 1},
                                    NewGiftL = lists:keystore(GiftId, #privilege_gift.id, GiftL, NewGift),
                                    Role2 = Role1#role{m_privilege = MPrivilege#m_privilege{gift = NewGiftL}},
                                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                                    Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                                    NewRole1 = role_trigger:fire(Evts, Role2),
                                    NewRole = sprite_hatch:fire(NewRole1),
                                    push_gift(NewRole),
                                    log:log_gain(Gain, Role, NewRole, ?LS("特权礼包"), util:fbin("特权礼包:~w", [GiftId])),
                                    {ok, set_timer(NewRole, NewGift)}
                            end
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("特权礼包"), util:fbin("特权礼包充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% 购买
-spec buy(#role{}, pos_integer()) -> {ok, #role{}}.
buy(Role = #role{lev = RLev, m_privilege = #m_privilege{gift = GiftL}, name = Name}, GiftId) ->
    Now = date:unixtime(),
    case privilege_data:get(GiftId) of
        Data = #privilege_data{pay_type = ?privilege_buy_gold, loss = Gold} ->
            Reward = privilege_data:gift_reward({GiftId, RLev}),
            case lists:keyfind(GiftId, #privilege_gift.id, GiftL) of
                false ->
                    Loss = format:val_to_loss([{?assets_gold, Gold}], privilege),
                    Gain = format:val_to_gain(Reward, privilege),
                    GL = Loss ++ Gain,
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole = #role{m_privilege = MPrivilege}} ->
                            ExpireTime = calc_expire_time(Data, Now),
                            NewGift = #privilege_gift{id = GiftId, buy_time = Now, expire_time = ExpireTime, status = 1},
                            NewGiftL = lists:keystore(GiftId, #privilege_gift.id, GiftL, NewGift),
                            NewRole1 = NRole#role{m_privilege = MPrivilege#m_privilege{gift = NewGiftL}},
                            NewRole = sprite_hatch:fire(NewRole1),
                            push_gift(NewRole),
                            notice_broadcase(GiftId, Name),
                            log:log_gain(GL, Role, NewRole, ?LS("特权礼包"), util:fbin("特权礼包:~w", [GiftId])),
                            {ok, set_timer(NewRole, NewGift)}
                    end;
                _ ->
                    {false, ?T("已购买该礼包")}
            end;
        _ ->
            {false, ?T("无法使用钻石购买")}
    end.

push_gift(#role{m_privilege = #m_privilege{gift = GiftL}}) ->
    CliL = [{GiftId, Status, max(ExpireTime - 1, 0)} || #privilege_gift{id = GiftId, status = Status, expire_time = ExpireTime} <- GiftL],
    sys_conn:pack_send(24502, {CliL}),
    ok.

%% 检查是否拥有指定特权
-spec is_effect(#role{}, pos_integer()) -> boolean().
is_effect(#role{m_privilege = #m_privilege{list = L}}, EffectId) ->
    case lists:keyfind(EffectId, #privilege.id, L) of
        #privilege{} -> true;
        _ -> false
    end.

%% 检查这个充值ID对应的礼包是否可购买,true为可以购买
-spec is_charge_privilege(#role{}, pos_integer()) -> boolean().
is_charge_privilege(Role = #role{m_privilege = #m_privilege{gift = GiftL}}, ChargeId) ->
    case privilege_data:charge(ChargeId) of
        GiftId when is_integer(GiftId) ->
            case lists:keyfind(GiftId, #privilege_gift.id, GiftL) of
                false -> true;
                _ ->
                    push_gift(Role),
                    false
            end;
        _ -> true
    end.

%% @doc 设置过期检查
set_timer(Role = #role{m_privilege = #m_privilege{list = L, gift = GiftL}}) ->
    Now = date:unixtime(),
    PriTime = [ExpireTime - Now || #privilege{expire_time = ExpireTime} <- L, ExpireTime > 0],
    GiftTime = [ExpireTime - Now || #privilege_gift{expire_time = ExpireTime} <- GiftL, ExpireTime > 0],
    case PriTime ++ GiftTime of
        [] -> Role;
        TL ->
            T = max(1, lists:min(TL)),
            role_timer:set(#timer{id = privilege_check_timer, timeout = T * 1000, m = ?MODULE, f = check, a = []}, Role)
    end.
set_timer(Role, #privilege{id = Id}) ->
    case privilege_data:get_privilege(Id) of
        #{expire_type := ?item_expire_null} -> Role;
        _ -> set_timer(Role)
    end;
set_timer(Role, #privilege_gift{id = Id}) ->
    case privilege_data:get(Id) of
        #privilege_data{limit_type = ?privilege_limit_forever} -> Role;
        _ -> set_timer(Role)
    end;
set_timer(Role, _Privilege) ->
    set_timer(Role).

%% @doc 过期检查
-spec check(#role{}) -> {ok, #role{}}.
check(Role) ->
    NRole = overdue(Role),
    {ok, set_timer(NRole)}.

%% 过期处理
overdue(Role = #role{m_privilege= MPrivilege = #m_privilege{list = List, gift = GiftL}}) ->
    Now = date:unixtime(),
    NewList = [Frame || Frame = #privilege{expire_time = ExpireTime} <- List, (ExpireTime =:= 0 orelse ExpireTime > Now)],
    NewGiftL = [Gift || Gift = #privilege_gift{expire_time = ExpireTime} <- GiftL, (ExpireTime =:= 0 orelse ExpireTime > Now)],
    NewMPrivilege = MPrivilege#m_privilege{list = NewList, gift = NewGiftL},
    NRole = Role#role{m_privilege = NewMPrivilege},
    push(NRole),
    push_gift(NRole),
    NewRole = sprite_hatch:fire(NRole),
    NewRole.

%%给远航特权加传闻
notice_broadcase(?privilege_shipping_purple_gift_id, Name) ->
    notice:broadcast(rumor_left_top, util:fbin(?T("~ts激活了远航高级特权！每天首次远航刷新必出<div fontcolor=#d63cfc>紫色</div>任务！~ts"),
        [color:format({role, Name}), color:format({href,{?click_type_privilege_purple, green, [], ?T("【我要激活】")}})]));
notice_broadcase(?privilege_shipping_orange_gift_id, Name) ->
    notice:broadcast(rumor_left_top, util:fbin(?T("~ts激活了远航豪华特权！每天第3次远航刷新必出<div fontcolor=#c26706>橙色</div>任务！~ts"),
        [color:format({role, Name}), color:format({href,{?click_type_privilege_purple, green, [], ?T("【我要激活】")}})]));
notice_broadcase(_, _Name) ->
    skip.
