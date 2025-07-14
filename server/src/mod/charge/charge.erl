%%----------------------------------------------------
%  充值处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(charge).
-export([
    init/0
    ,login/1
    ,cli_info/1
    ,notice/3
    ,pay/3
    ,ready/1
    ,zero_flush/1
    ,fire/2
]).
-export([
    gm_pay/2
    ,gm_fire/2
]).
-include("common.hrl").
-include("role.hrl").
-include("charge.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("assets.hrl").
-include("var.hrl").
-include("holiday_return.hrl").

%% @doc gm调起充值 不会有充值订单，会走整个充值流程
-spec gm_pay(#role{}, pos_integer()) -> #role{}.
gm_pay(Role, Opt = #{money:=Money, gold:=Gold0, package_id:=PackageId}) ->
    CurrencyType = gm,
    Sn = ?LS("gm"),
    DataMod = charge_lib:data_mod(),
    {Gold, VipExp} = case DataMod:get(PackageId) of
                         #charge_data{gold = Gold1, vip_exp = VipExp0} -> {Gold1, VipExp0};
                         _ when Gold0 > 0 -> {Gold0, Gold0};  %% 任意充值类型
                         _ ->
                             Gold1 = charge_lib:currency_to_gold(CurrencyType, Money),
                             {Gold1, Gold1}
                     end,
    case role_gain:do(Role, [#gain{label=gold_acc, val=Gold}, #gain{label=gold, val=Gold},#gain{label=vip_exp,val=VipExp}]) of
        {ok, Role1} ->
            case Gold > 0 of
                true -> notice:alert(color:msg(?T("充值成功，获得~s~s"), [{assets,gold}, {green,Gold}]));
                _ -> skip
            end,
            log:log_assets(gold, Role, Role1, ?log_charge, util:fbin("充值:money=~w,sn=~ts package=~w", [Money, Sn, PackageId])),
            ?INFO("角色[~ts]gm补订单，充值金额:~f 获得:~w package_id:~w", [Role1#role.name, Money, Gold, PackageId]),
            fire(Role1, Opt#{gold:=Gold, vip_exp => VipExp, data_mod => DataMod, sn => Sn, package_name => ?LS("gm补订单"), currency_type => gm, flag => gm});
        _ ->
            ?ERR("角色Id:~w, 名字:~w, gm补订单损益操作失败", [Role#role.id, Role#role.name]),
            Role
    end.
gm_fire(Role, Opt = #{money:=Money, gold:=Gold, vip_exp := VipExp, package_id:=PackageId}) ->
    %% apply(Mod, Fun, [Role, Opt | Args]) -> {ok, NRole, NOpt}
    FireList = [
        {vip, charge, []},
        {month_fund, fire, []},  %% 由于要先激活月卡再开启月基金，所以基金要在月卡前校验
        {month_card, activate1, []},
        {month_card, activate2, []},
        {holiday_rule_charge, buy, []},
        {star_gift, buy, []},
        {charge_misc, fire_loop_gift, []},
        {charge_misc, fire_day_gift, []},
        {privilege, fire, []},
        {guild_mem_red_packet, fire, []},
        {charge_misc, fire_day_first_charge, []},
        {holiday_war_order, fire, []},
        {holiday_holy_eqm, buy, []},
        {holiday_return, return_discount, []},
        {holiday_return, fire_gift, []},
        {holiday_personal_gift, buy, []},
        {charge_misc, fire_9377_vip, []},
        {charge_misc, fire_week_gift, []},
        {charge_misc, skin_mall_buy, []},
        {arena_elite_war_order, fire, []},
        {holiday_fire_gift, buy, []},
        {holiday_personal_fire_gift, buy, []},
        {holiday_charge_rebate, fire, []},
        {planes_war_order, fire, []},
        {holiday_new_war_order, fire, []},
        {subscriber, fire, []},
        {holiday_dime, fire, []},
        {personal_push_gift, buy, []},
        {holiday_new_week_card, fire, []}
    ],
    {Role1, NOpt} = do_fire(FireList, Role, Opt),
    {ok, Role2} = acc_charge_num(Role1, NOpt),
    Role3 = return_charge(Role2, NOpt),
    Role4 = role_trigger:fire([#evt_pay{gold = Gold, info = NOpt}, #evt_pay_acc{gold = Gold}, #evt_charge_acc{gold = VipExp}], Role3),
    Role5 = day_goals:do_ref2(Role4, charge, VipExp, PackageId),
    Role6 = var:set_charge_count(Role5, VipExp),
    Role7 = holiday_return_new:return_first_charge_log(Role6, NOpt),
    {ok, Role8} = holiday_lucky_dog_lib:fire(Role7, charge_rmb, Money),
    NRole = Role8,
    NewRole = case Money >= 1 of
                  true ->
                      var:add_var(NRole, day, ?var_day_charge, 1, 0);
                  _ ->
                      NRole
              end,
    do_push_info(NewRole, Opt),
    NewRole.

%% @doc 初始化
init() -> #m_charge{}.

%% @doc 登录准备数据
ready(Role) ->
    Var = var:get_var(Role, day, ?var_day_charge, 0),
    role:pack_send(Role, 21002, {Var}),
%%    charge_misc:push_first_gift(Role),  %% 改由客户端请求
    ok.

%% @doc 零点更新
zero_flush(Role) ->
    Var = var:get_var(Role, day, ?var_day_charge, 0),
    role:pack_send(Role, 21002, {Var}),
    ok.

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{id = {Rid, SrvId}, pid = RolePid, account = _Account}) ->
    %% case db:get_all("select sn, money, gold, package_id from mod_charge where account=? and srv_id=? and status=0", [Account, SrvId]) of
    %%     {ok, Data} ->
    %%         deal_charge(Data, Role, login);
    %%     _Err ->
    %%         ?ERR("角色[~ts]登录处理订单失败：~w", [Role#role.name, _Err]),
    %%         ok
    %% end.
    case ets:match_object(charge_sn, {'_', Rid, SrvId}) of
        L = [_ | _] -> [role:apply(async, RolePid, {?MODULE, pay, [Sn, login]}) || {Sn, _, _} <- L];
        _ -> skip
    end,
    charge_misc:handle(Role).

%% @doc 客户端信息
-spec cli_info(#role{}) -> tuple().
cli_info(#role{platform = <<"verifyios">>}) ->
    DataMod = charge_lib:data_mod(),
    Fun =
    fun(Id) ->
            case DataMod:get(Id) of
                #charge_data{val = Rmb, name = Name, gold = GetGold, pic = Pic, is_iosverify = ?true} ->
                    {true, {Id, Name, round(Rmb * 100), GetGold, 0, ?false, Pic}};
                _ ->
                    false
            end
    end,
    L = lists:filtermap(Fun, DataMod:list()),
    {L};
cli_info(_Role = #role{m_charge = #m_charge{charge_list = ChargeList}}) ->
    DataMod = charge_lib:data_mod(),
    Fun =
    fun(Id) ->
            case DataMod:get(Id) of
                #charge_data{val = Rmb, name = Name, gold = GetGold, first_add = FirstGold, add = AddGold0, pic = Pic, is_show = ?true} ->
                    IsFirst1 = case FirstGold > 0 andalso not lists:keymember(Id, 1, ChargeList) of
                                   true -> ?true;
                                   _ -> ?false
                               end,
                    AddGold =
                    case IsFirst1 of
                        ?true -> FirstGold;
                        _ -> AddGold0
                    end,
                    {true, {Id, Name, round(Rmb * 100), GetGold, AddGold, IsFirst1, Pic}};
                _ ->
                    false
            end
    end,
    L = lists:filtermap(Fun, DataMod:list()),
    {L}.

%% @doc 通知角色处理订单
-spec notice(pos_integer(), bitstring(), bitstring()) -> ok | offline.
notice(Rid, SrvId, Sn) ->
    ets:insert(charge_sn, {Sn, Rid, SrvId}),
    case role_query:pid(by_id, {Rid, SrvId}) of
        {ok, Pid} ->
            role:apply(async, Pid, {?MODULE, pay, [Sn, notice]}),
            ok;
        _ ->
            ?INFO("角色[~w:~s]不在线，订单在上线时处理:~s", [Rid, SrvId, Sn]),
            offline
    end.

%% @doc 订单处理
-spec pay(#role{}, Sn::bitstring(), atom()) -> {sync, #role{}} | ok.
pay(Role = #role{account = Account, id = {Rid, SrvId}}, Sn, Flag) ->
    case db:get_row("select status, rid, srv_id, money, gold, package_id, package_name, currency_type, channel, pay_channel, category from mod_charge where sn = ?", [Sn]) of
        {ok, [0, Rid, SrvId, Money, Gold, PackageId, PackageName, CurrencyType, Channel, PayChannel, Category]} ->
            ets:delete(charge_sn_fail, Sn),
            NewMoney = util:if_true(PackageId =:= 1705, float(util:uround(Money)), Money),
            {sync, do_deal_charge(Role, #{sn=>Sn, money=>NewMoney, gold=>Gold, package_id=>PackageId, package_name=>PackageName, currency_type=>CurrencyType, channel=>Channel, pay_channel=>PayChannel, category=>Category, flag=>Flag, db_money => Money})};
        {ok, [1,Rid,SrvId | _]} ->
            ets:delete(charge_sn, Sn),
            ?ERR("角色[~ts]无法处理订单[~ts],订单已处理", [Role#role.name, Sn]),
            ok;
        {ok, R} ->
            ?ERR("角色[~ts]无法处理订单[~ts],订单信息异常:~w", [Role#role.name, Sn, R]),
            ok;
        _Err ->
            ?ERR("角色[~ts]处理订单[~ts]时发生异常:~w", [Role#role.name, Sn, _Err]),
            ok
    end.

%% 订单处理
%% deal_charge([], Role, _Flag) ->
%%     {ok, Role};
%% deal_charge([[Sn, Money, Gold, PackageId, PackageName, CurrencyType, Channel, PayChannel, Category] | T], Role, Flag) ->
%%     NRole = do_deal_charge(Role, #{sn=>Sn, money=>Money, gold=>Gold, package_id=>PackageId, package_name=>PackageName, currency_type=>CurrencyType, channel=>Channel, pay_channel=>PayChannel, category=>Category, flag=>Flag}),
%%     deal_charge(T, NRole, Flag).
do_deal_charge(Role = #role{lev = Lev, reg_time = RegTime, platform = <<"verifyios">>}, Opt = #{sn:=Sn, money:=Money, gold:=Gold0, package_id:=PackageId, package_name:=PackageName, flag:=Flag}) ->
    Now = date:unixtime(),
    DataMod = charge_lib:data_mod(),
    #charge_data{items = Items, vip_exp = VipExp, gold = Gold1} = DataMod:get(PackageId),
    case db:execute("update mod_charge set status = 1, lev=?, reg_time=?, time_deal = ? where sn =?", [Lev, RegTime, Now, Sn]) of
        {ok, _} ->
            Gold = max(Gold0, Gold1),
            GL0 = format:val_to_gain(Items, charge),
            GL = [#gain{label=gold_acc, val=Gold}, #gain{label=vip_exp,val=VipExp} | GL0],
            case role_gain:do(Role, GL) of
                {ok, Role1} ->
                    ets:delete(charge_sn, Sn),
                    notice:alert(format:gain_text(GL0, Role1)),
                    log:log_assets(gold, Role, Role1, ?log_charge, util:fbin("充值:money=~w,sn=~ts package=~w:~ts", [Money, Sn, PackageId, PackageName])),
                    ?INFO("角色[~ts]订单:~s 充值:~f 获得:~w package_id:~w:~ts Flag:~w", [Role1#role.name, Sn, Money, Gold, PackageId, PackageName, Flag]),
                    fire(Role1, Opt#{gold:=Gold, vip_exp => VipExp, data_mod => DataMod});
                _ ->
                    ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
                    Role
            end;
        _Err ->
            ?ERR("角色[~ts]处理订单[~s]时失败了;~w", [Role#role.name, Sn, _Err]),
            Role
    end;
do_deal_charge(Role = #role{lev = Lev, reg_time = RegTime}, Opt = #{sn:=Sn, money:=Money, gold:=Gold0, package_id:=PackageId, package_name:=PackageName, currency_type:=CurrencyType, flag:=Flag}) ->
    Now = date:unixtime(),
    DataMod = charge_lib:data_mod(),
    {Gold, VipExp} = case DataMod:get(PackageId) of
        #charge_data{gold = Gold1, vip_exp = VipExp0} -> {Gold1, VipExp0};
        _ when Gold0 > 0 -> {Gold0, Gold0};  %% 任意充值类型
        _ ->
            Gold1 = charge_lib:currency_to_gold(CurrencyType, Money),
            {Gold1, Gold1}
    end,
    case db:execute("update mod_charge set status = 1, gold=?, lev=?, reg_time=?, time_deal = ? where sn =?", [Gold, Lev, RegTime, Now, Sn]) of
        {ok, _} ->
            ets:delete(charge_sn, Sn),
            case role_gain:do(Role, [#gain{label=gold_acc, val=Gold}, #gain{label=gold, val=Gold},#gain{label=vip_exp,val=VipExp}]) of
                {ok, Role1} ->
                    case Gold > 0 of
                        true -> notice:alert(color:msg(?T("充值成功，获得~s~s"), [{assets,gold}, {green,Gold}]));
                        _ -> skip
                    end,
                    log:log_assets(gold, Role, Role1, ?log_charge, util:fbin("充值:money=~w,sn=~ts package=~w:~ts", [Money, Sn, PackageId, PackageName])),
                    ?INFO("角色[~ts]订单:~s 充值:~f 获得:~w package_id:~w:~ts Flag:~w", [Role1#role.name, Sn, Money, Gold, PackageId, PackageName, Flag]),
                    fire(Role1, Opt#{gold:=Gold, vip_exp => VipExp, data_mod => DataMod});
                _ ->
                    ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
                    Role
            end;
        _Err = {error,{'EXIT',{{failed_to_recv_packet_header,timeout},_}}} ->
            ?ERR("角色[~ts]处理订单[~s]时失败了deal_time=~w; ~w", [Role#role.name, Sn, Now, _Err]),
            charge_mgr:info({delay_check, Sn, Now}),
            server_monitor:error(?error_pay),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("充值处理失败"), util:fbin(?LS("角色[~w:~ts]充值处理失败，需上线查看服务器状态"), [Role#role.id, Role#role.name]), _Err),
            Role;
        _Err = {error,{'EXIT',{mysql_timeout,_,{}}}} ->
            ?ERR("角色[~ts]处理订单[~s]时失败了deal_time=~w; ~w", [Role#role.name, Sn, Now, _Err]),
            charge_mgr:info({delay_check, Sn, Now}),
            server_monitor:error(?error_pay),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("充值处理失败"), util:fbin(?LS("角色[~w:~ts]充值处理失败，需上线查看服务器状态"), [Role#role.id, Role#role.name]), _Err),
            Role;
        _Err ->
            ?ERR("角色[~ts]处理订单[~s]时失败了;~w", [Role#role.name, Sn, _Err]),
            charge_mgr:info({delay_check, Sn, Now}),
            server_monitor:error(?error_pay),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("充值处理失败"), util:fbin(?LS("角色[~w:~ts]充值处理失败，需马上上线查看处理"), [Role#role.id, Role#role.name]), _Err),
            Role
    end.

%% @doc 充值事件
fire(Role = #role{assets = #assets{gold = OldGold}, platform = <<"verifyios">>}, Opt = #{gold:=Gold}) ->
    %% apply(Mod, Fun, [Role, Opt | Args]) -> {ok, NRole, NOpt}
    FireList = [
        {vip, charge, []}
    ],
    {Role1, NOpt} = do_fire(FireList, Role, Opt),
    Role2 = role_trigger:fire(#evt_pay{gold = Gold, info = NOpt}, Role1),
    NRole = #role{assets = #assets{gold = NewGold}} = Role2,
    NewRole = var:add_var(NRole, day, ?var_day_charge, 1, 0),
    do_push_info(NewRole, Opt),
    log:save(pay, {NewRole, NOpt#{gold := Gold + NewGold - OldGold}}),
    NewRole;
fire(Role = #role{assets = #assets{gold = OldGold}}, Opt = #{money:=Money, gold:=Gold, vip_exp := VipExp, package_id:=PackageId}) ->
    %% apply(Mod, Fun, [Role, Opt | Args]) -> {ok, NRole, NOpt}
    FireList = [
        {vip, charge, []},
        {month_fund, fire, []},  %% 由于要先激活月卡再开启月基金，所以基金要在月卡前校验
        {month_card, activate1, []},
        {month_card, activate2, []},
        {holiday_rule_charge, buy, []},
        {star_gift, buy, []},
        {charge_misc, fire_loop_gift, []},
        {charge_misc, fire_day_gift, []},
        {privilege, fire, []},
        {guild_mem_red_packet, fire, []},
        {charge_misc, fire_day_first_charge, []},
        {holiday_war_order, fire, []},
        {holiday_holy_eqm, buy, []},
        {holiday_return, return_discount, []},
        {holiday_return, fire_gift, []},
        {holiday_personal_gift, buy, []},
        {charge_misc, fire_9377_vip, []},
        {charge_misc, fire_week_gift, []},
        {charge_misc, skin_mall_buy, []},
        {arena_elite_war_order, fire, []},
        {holiday_fire_gift, buy, []},
        {holiday_personal_fire_gift, buy, []},
        {holiday_charge_rebate, fire, []},
        {planes_war_order, fire, []},
        {holiday_new_war_order, fire, []},
        {subscriber, fire, []},
        {holiday_dime, fire, []},
        {personal_push_gift, buy, []},
        {holiday_new_week_card, fire, []}
        ],
    {Role1, NOpt} = do_fire(FireList, Role, Opt),
    {ok, Role2} = acc_charge_num(Role1, NOpt),
    Role3 = return_charge(Role2, NOpt),
    Role4 = role_trigger:fire([#evt_pay{gold = Gold, info = NOpt}, #evt_pay_acc{gold = Gold}, #evt_charge_acc{gold = VipExp}], Role3),
    Role5 = day_goals:do_ref2(Role4, charge, VipExp, PackageId),
    Role6 = var:set_charge_count(Role5, VipExp),
    Role7 = holiday_return_new:return_first_charge_log(Role6, NOpt),
    {ok, Role8} = holiday_lucky_dog_lib:fire(Role7, charge_rmb, Money),
    NRole = #role{assets = #assets{gold = NewGold}} = Role8,
    NewRole = case Money >= 1 of
                  true ->
                      var:add_var(NRole, day, ?var_day_charge, 1, 0);
                  _ ->
                      NRole
              end,
    log:save(pay, {NewRole, NOpt#{gold := Gold + NewGold - OldGold}}),
    do_push_info(NewRole, Opt),
    NewRole.

do_fire([], Role, Opt) ->
    {Role, Opt};
do_fire([{Mod, Fun, Args} | T], Role, Opt) ->
    case apply(Mod, Fun, [Role, Opt | Args]) of
        ok -> do_fire(T, Role, Opt);
        {ok, NRole = #role{}} -> do_fire(T, NRole, Opt);
        {ok, NRole = #role{}, NewOpt} -> do_fire(T, NRole, NewOpt);
        _Err ->
            ?ERR("角色[~ts]调用方法~w:~w 出错:~w", [Role#role.name, Mod, Fun, _Err]),
            do_fire(T, Role, Opt)
    end.

%% 计算充值次数
acc_charge_num(Role = #role{m_charge = MCharge = #m_charge{charge_list = ChargeList, warehouse_charge_list = WareHouseChargeList}}, #{gold:=Gold, package_id:=PackageId, money := Money, flag := Flag, data_mod := DataMod}) ->
    NewWareHouseChargeList = [{date:unixtime(), PackageId, util:round(Money)} | WareHouseChargeList],
    {AddGold, NRole} =
    case DataMod:get(PackageId) of
        #charge_data{first_add = FirstGold, add = AddGold0} ->
            case lists:keyfind(PackageId, 1, ChargeList) of
                false ->
                    NewChargeList = [{PackageId, 1} | ChargeList],
                    RtnRole = Role#role{m_charge = MCharge#m_charge{charge_list = NewChargeList, warehouse_charge_list = NewWareHouseChargeList}},
                    {FirstGold, RtnRole};
                {_, N} ->
                    NewChargeList = lists:keyreplace(PackageId, 1, ChargeList, {PackageId, N + 1}),
                    RtnRole = Role#role{m_charge = MCharge#m_charge{charge_list = NewChargeList, warehouse_charge_list = NewWareHouseChargeList}},
                    {AddGold0, RtnRole}
            end;
        _ ->
            {0, Role}
    end,
    case AddGold > 0 of
        true ->
            mail:send(Role, {?T("充值返利"), util:fbin(?T("恭喜您充值成功，获得~w钻石。并且额外获得充值返利~w钻石。\n希望您在游戏中再接再厉，独占鳌头！"), [Gold, AddGold]), [{gold,AddGold}], [], ?T("充值返利")});
        _ -> skip
    end,
    {ok, NRole}.

%% 绑定回归后充值额度
return_charge(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{bind_code = BindCode, bind_charge = BindCharge}}, #{money := Money}) ->
    case BindCode > 0 of
        true ->
            NewMoney = util:round(Money),
            NRole = Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{bind_charge = BindCharge + NewMoney}},
            invite_code_return:sync_info(NRole),
            NRole;
        _ ->
            Role
    end.

%% 三倍充值处理
%% triple_rebate(Role, #{gold := Gold, data_mod := DataMod, package_id := PackageId}) ->
%%     Role2 =
%%     case DataMod:get(PackageId) of
%%         #charge_data{type = 0} ->
%%                 case charge_misc:has_triple_rebate(Role) of
%%                      true ->
%%                          case charge_misc:use_triple_rebate(Role) of
%%                              {TripleId, Role1} ->
%%                                  case charge_data:get_triple_rebate(TripleId) of
%%                                      #triple_rebate_data{reward_times = Times} ->
%%                                          TripleGoid = Gold * Times,
%%                                          mail:send(Role, {?T("三倍返利"), util:fbin(?T("恭喜您充值成功，获得~w蓝钻。并且额外获得充值返利~w红钻。\n希望您在游戏中再接再厉，独占鳌头！"), [Gold, TripleGoid]), [{red_gold,TripleGoid}], [], ?T("三倍返利")}),
%%                                          Role1;
%%                                      _ ->
%%                                         Role1
%%                                  end;
%%                              false ->
%%                                  Role
%%                          end;
%%                      _ ->
%%                         Role
%%                 end;
%%             _ ->
%%                 Role
%%         end,
%%     NRole = charge_misc:triple_rebate(Role2),
%%     {ok, NRole}.

%% 消息推送
do_push_info(_Role, #{flag := login}) -> pass;
do_push_info(Role, _Opt) ->
    ready(Role),
    role:pack_send(Role, 21005, charge_misc:info_triple_rebate(Role)),
    checkin:push(Role),
    role_lib:push_assets(Role),
    role_lib:push_base_info(Role),
    role:redirect(Role, 16700, {}),
    partner:push_partner_bag(Role),
    ok.
