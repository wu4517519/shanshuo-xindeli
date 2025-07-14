%%----------------------------------------------------
%% 原力水晶
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(cystal_resonate).
-export([
    info/1
    ,clear_cell/1
    ,logout/1
    ,put_resonate/3
    ,fetch_resonate/3
    ,flush_cool/2
    ,unlock_pos/3
    ,cystal_lev_up/1
    ,cystal_lev_up_power/1
    ,cystal_break/1
    ,get_ids/1
    ,fire_cystal_max_lev/1
    ,fire/1
    ,check_open/1
    ,can_employ/2
]).
-include("common.hrl").
-include("role.hrl").
-include("resonate.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("vip.hrl").

%% @doc 容错处理：若槽位中的英雄找不到了，就把该位置置空
-spec clear_cell(#role{}) -> #role{}.
clear_cell(Role = #role{m_resonate = MR = #m_resonate{res_list= ResList}}) ->
    Fun = fun({Pos, PId, CoolTime}, Acc) ->
        case partner_lib:get_partner(Role, PId) of
            #partner{end_time = EndTime} when EndTime =:= 0 ->
                [{Pos, PId, CoolTime} | Acc];
            _ when PId =:= 0 ->
                [{Pos, PId, CoolTime} | Acc];
            _ ->
                ?ERR("玩家：~w,名字：~w, 共鸣槽位容错处理时英雄Id:~w不存在", [Role#role.id, Role#role.name, PId]),
                [{Pos, 0, 0} | Acc]
        end
    end,
    NewResList = lists:foldl(Fun, [], ResList),
    NewRole = Role#role{m_resonate = MR#m_resonate{res_list = NewResList}},
    NewRole.

%% @doc 登出处理
-spec logout(#role{}) -> {ok, #role{}}.
logout(Role = #role{m_vip = #m_vip{lev = VipLev}, m_resonate = #m_resonate{cystal_lev = CystalLev}}) ->
    LogLev = var:get_var(Role, other, ?var_other_cystal_lev_log, 0),
    NRole1 =
    case CystalLev =/= LogLev of
        true ->
            log:save(resonate_cystal_lev, {Role, util:fbin(?LS("水晶等级：~w，VIP等级：~w"), [CystalLev, VipLev])}),
            var:set_var(Role, other, ?var_other_cystal_lev_log, CystalLev);
        _->
            Role
    end,
    {ok, NRole1}.

%% @doc 请求水晶信息
-spec info(#role{}) -> ok.
info(Role = #role{m_resonate = #m_resonate{cystal_lev = Lev, list = List, res_list = ResList, item_count = ItemCount, gold_count = GoldCount}}) ->
    MaxLev = var:get_var(Role, other, ?var_other_cystal_lev_limit, resonate_data:get_const(cystal_pre_lev_limit)),
    Flag = var:get_var(Role, other, ?var_other_cystal_break_flag, ?false),
    sys_conn:pack_send(26425, {Lev, List, ResList, GoldCount, ItemCount, MaxLev, Flag}).


%% @doc 放入共鸣英雄
-spec put_resonate(#role{}, pos_integer(), pos_integer()) -> {false, string()} | {ok, #role{}}.
put_resonate(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}, m_resonate = MR = #m_resonate{list = List, cystal_lev = CystalLev, res_list = ResList}}, PartnerId, Pos) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Now = date:unixtime(),
            Flag1 = lists:keymember(PartnerId, 2, List),
            Flag2 = var:get_var(Role, other, ?var_other_cystal_break_flag, ?false),
            case Flag1 =:= false orelse (Flag1 =:= true andalso Flag2 =:= ?true) of
                true ->
                    case lists:keyfind(Pos, 1, ResList) of
                        {Pos, _, CoolTime} when CoolTime > Now ->
                            {false, ?T("请在槽位冷却时间结束后再进行共鸣")};
                        {Pos, OldPartnerId, _CoolTime} when OldPartnerId =/= 0 ->
                            {false, ?T("该位置已有其他共鸣英雄")};
                        {Pos, 0, _CoolTime} ->
                            case partner_lib:get_partner(Role, PartnerId) of
                                #partner{end_time = EndTime} when EndTime =/= 0 ->
                                    {false, ?T("赋能英雄不能共鸣")};
                                #partner{resonate_lev = ResLev} when ResLev =/= 0 ->
                                    {false, ?T("英雄正在共鸣中")};
                                #partner{lev = OldLev} when OldLev > CystalLev ->
                                    {false, ?T("请放入不高于水晶等级的英雄")};
                                P = #partner{bid = Bid, lev = OldLev, break_lev = OldBreakLev} ->
                                    NewResList = lists:keystore(Pos, 1, ResList, {Pos, PartnerId, 0}),
                                    LimitLev = partner_data:get_partner_cystal_lev_limit(Bid),
                                    NewLev = min(LimitLev, CystalLev),
                                    NewBreakLev = partner_lib:get_break_by_lev(P#partner{lev = NewLev}),
                                    NewP = P#partner{lev = NewLev, break_lev = NewBreakLev, resonate_lev = OldLev, resonate_break_lev = OldBreakLev},
                                    NRole1 = Role#role{m_resonate = MR#m_resonate{res_list = NewResList}},

                                    NewPartner = #partner{id = PartnerId} = partner_lib:calc_attr(NRole1, NewP),
                                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                                    NewRole0 = NRole1#role{partner_bag = NewPB},
                                    {ok, NRole2} = role_misc:calc_power(NewRole0),
                                    partner:push_ref_partner(NRole2, NewPartner),
                                    NewRole = partner_lib:ref_formation_attr(NRole2, PartnerId),
                                    catch endless_employ:sync(NewRole),
%%                                    NewRole = partner:do_ref_partner(NRole2, NewP),
                                    info(NewRole),
                                    {ok, NewRole};
                                _ ->
                                    {false, ?T("找不到该英雄")}
                            end;
                        _ ->
                            {false, ?T("该位置未解锁")}
                    end;
                _ ->
                    {false, ?T("水晶达到最大等级之前，供奉英雄不能共鸣")}
            end
    end.


%% @doc 卸下共鸣英雄
-spec fetch_resonate(#role{}, pos_integer(), pos_integer()) -> {false, string()} | {ok, #role{}}.
fetch_resonate(Role = #role{m_resonate = MR = #m_resonate{res_list = ResList}}, PartnerId, Pos) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case lists:keyfind(Pos, 1, ResList) of
                {Pos, PartnerId, CoolTime} when CoolTime =:= 0 ->
                    case partner_lib:get_partner(Role, PartnerId) of
                        P = #partner{resonate_lev = ResonateLev, resonate_break_lev = ResonateBreakLev} ->
                            NewCoolTime = resonate_data:get_const(cell_cool_time),
                            NewResList = lists:keystore(Pos, 1, ResList, {Pos, 0, date:unixtime() + ?minu_s(NewCoolTime)}),
                            NewP = P#partner{lev = ResonateLev, break_lev = ResonateBreakLev, resonate_lev = 0, resonate_break_lev = 0},
                            NRole1 = Role#role{m_resonate = MR#m_resonate{res_list = NewResList}},
                            NRole2 = partner:do_ref_partner(NRole1, NewP),
                            NewRole = drop_artifact(NRole2, NewP),    %% 卸下可能装备的符文
                            info(NewRole),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("找不到该英雄")}
                    end;
                _ ->
                    {false, ?T("卸下失败")}
            end
    end.

%% @doc 刷新槽位冷却时间
-spec flush_cool(#role{}, pos_integer()) -> {false, string()} | {ok, #role{}}.
flush_cool(Role = #role{m_resonate = #m_resonate{res_list = ResList}}, Pos) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case lists:keyfind(Pos, 1, ResList) of
                {Pos, 0, CoolTime} when CoolTime =/= 0 ->
                    Expend = resonate_data:get_const(cell_flush_expend),
                    Loss = format:val_to_loss(Expend, cell_flush_expend),
                    case role_gain:do_notice(Role, Loss) of
                        {ok, NRole = #role{m_resonate = MR}} ->
                            log:log_gain(Loss, Role, NRole, ?LS("刷新槽位冷却时间"), util:fbin(?T("共鸣水晶刷新槽位冷却时间, 位置:~w"), [Pos])),
                            NewResList = lists:keyreplace(Pos, 1, ResList, {Pos, 0, 0}),
                            NewRole = NRole#role{m_resonate = MR#m_resonate{res_list = NewResList}},
                            info(NewRole),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("选择的位置有误")}
            end
    end.

%% @doc 解锁共鸣槽位
-spec unlock_pos(#role{}, pos_integer(), pos_integer()) -> {false, string()} | {ok, #role{}}.
unlock_pos(Role = #role{m_vip = #m_vip{lev = VipLev}, m_resonate = #m_resonate{res_list = ResList, item_count = ItemCount, gold_count = GoldCount}}, Pos, Type) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            PosList = [RPos || {RPos, _, _} <- ResList],
            MaxPos = lists:max(PosList),
            CellMax = case var:get_var(Role, other, ?var_other_cystal_break_flag, ?false) of
                          ?true ->
                              resonate_data:get_const(cell_max) + 5;
                          _ ->
                              resonate_data:get_const(cell_max)
                      end,
            case MaxPos < CellMax of
                true ->
                    case Pos =:= MaxPos + 1 of
                        true ->
                            case lists:keyfind(Pos, 1, ResList) of
                                false ->
                                    Count = util:if_true(Type =:= ?unlock_type_item, ItemCount + 1, GoldCount + 1),
                                    {Expend1, Expend2} = resonate_data:get_unlock_expend(Count),
                                    Expend = util:if_true(Type =:= ?unlock_type_item, Expend1, Expend2),
                                    Loss = format:val_to_loss(Expend, cell_unlock_expend),
                                    case role_gain:do_notice(Role, Loss) of
                                        {ok, NRole = #role{m_resonate = MR}} ->
                                            log:log_gain(Loss, Role, NRole, ?LS("解锁槽位"), util:fbin(?T("共鸣水晶解锁槽位:~w"), [Pos])),
                                            NewResList = lists:keystore(Pos, 1, ResList, {Pos, 0, 0}),
                                            NewRole = case Type =:= ?unlock_type_item of
                                                          true ->
                                                              NRole#role{m_resonate = MR#m_resonate{res_list = NewResList, item_count = Count}};
                                                          _ ->
                                                              NRole#role{m_resonate = MR#m_resonate{res_list = NewResList, gold_count = Count}}
                                                      end,
                                            LogCell = var:get_var(NewRole, other, ?var_other_cystal_cell_log, 0),
                                            log:save(resonate_cystal_cell, {NewRole, util:fbin(?LS("水晶付费开槽数：~w，VIP等级：~w"), [LogCell + 1, VipLev])}),
                                            NewRole1 = var:set_var(NewRole, other, ?var_other_cystal_cell_log, LogCell + 1),
                                            info(NewRole1),
                                            {ok, NewRole1};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg}
                                    end;
                                _ ->
                                    {false, ?T("该位置已解锁")}
                            end;
                        _ ->
                            {false, ?T("该位置暂不可解锁")}
                    end;
                _ ->
                    {false, ?T("解锁槽位已达上限")}
            end
    end.

%% @doc 水晶升级
-spec cystal_lev_up(#role{}) -> {false, string()} | {ok, #role{}}.
cystal_lev_up(Role = #role{m_resonate = #m_resonate{cystal_lev = CystalLev}}) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case var:get_var(Role, other, ?var_other_cystal_break_flag, ?false) of
                ?true ->
                    MaxLev = var:get_var(Role, other, ?var_other_cystal_lev_limit, resonate_data:get_const(cystal_pre_lev_limit)),
                    case CystalLev < MaxLev of
                        true ->
                            Expend = resonate_data:get_cystal_lev_expend(CystalLev),
                            Loss = format:val_to_loss(Expend, cystal_lev_up_expend),
                            case role_gain:do_notice(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                                {ok, NRole = #role{m_resonate = MR}} ->
                                    log:log_gain(Loss, Role, NRole, ?LS("水晶升级"), util:fbin(?T("水晶从~w级升级到:~w"), [CystalLev, CystalLev + 1])),
                                    NRole1 = NRole#role{m_resonate = MR#m_resonate{cystal_lev = CystalLev + 1}},
                                    NRole2_1 = cystal_lev_change(NRole1),
                                    {ok, NRole2} = role_misc:calc_power(NRole2_1),
                                    NRole3 = partner_lib:ref_partner_by_type(NRole2, [0], []),
                                    info(NRole3),
                                    catch endless_employ:sync(NRole3),
                                    {ok, NRole3};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        _ ->
                            {false, ?T("水晶已达最大等级")}
                    end;
                _ ->
                    {false, ?T("水晶突破后才可进行升级")}
            end
    end.

%% @doc 水晶突破
-spec cystal_break(#role{}) -> {false, string()} | {ok, #role{}}.
cystal_break(Role = #role{m_resonate = MR = #m_resonate{cystal_lev = CystalLev, list = List, res_list = ResList}}) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            PreLevLimit = resonate_data:get_const(cystal_pre_lev_limit),
            Flag = var:get_var(Role, other, ?var_other_cystal_break_flag, ?false),
            case CystalLev >= PreLevLimit andalso Flag =:= ?false of
                true ->
                    Length = length(List),
                    Fun1 = fun({_, PId}, {Acc1, Acc2}) when Acc1 > 0 ->
                            {Acc1 - 1, [{Acc1, PId, 0} | Acc2]};
                        ({_, _PId}, {Acc1, Acc2}) ->
                            {Acc1, Acc2}
                    end,
                    {_, ResList1} = lists:foldl(Fun1, {Length, []}, List),
                    Fun2 = fun({Pos, PId, CoolTime}, Acc) ->
                            [{Pos + Length, PId, CoolTime} | Acc]
                        end,
                    ResList2 = lists:foldl(Fun2, [], ResList),
                    NewResList = ResList1 ++ ResList2,
                    NRole1 = Role#role{m_resonate = MR#m_resonate{res_list = NewResList}},
                    NRole2 = change_lev(NRole1, CystalLev, ResList1),
                    NewRole = var:set_var(NRole2, other, ?var_other_cystal_break_flag, ?true),
                    info(NewRole),
                    {ok, NewRole};
                _ ->
                    {false, ?T("水晶暂不可进行突破")}
            end
    end.

%% 将供奉阵容中的英雄自动放入共鸣前五个槽位
change_lev(Role, _CystalLev, []) ->
    Role;
change_lev(Role = #role{id = RoleId, name = Name}, CystalLev, [{_, PartnerId, _} | Other]) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            ?ERR("玩家~w,名字：~w自动上阵供奉英雄阵容时失败：~w", [RoleId, Name, PartnerId]),
            change_lev(Role, CystalLev, Other);
        #partner{resonate_lev = ResLev} when ResLev =/= 0 ->
            ?ERR("玩家~w,名字：~w自动上阵供奉英雄阵容时失败：~w", [RoleId, Name, PartnerId]),
            change_lev(Role, CystalLev, Other);
        #partner{lev = OldLev} when OldLev > CystalLev ->
            ?ERR("玩家~w,名字：~w自动上阵供奉英雄阵容时失败：~w", [RoleId, Name, PartnerId]),
            change_lev(Role, CystalLev, Other);
        P = #partner{bid = Bid, lev = OldLev, break_lev = OldBreakLev} ->
            LimitLev = partner_data:get_partner_cystal_lev_limit(Bid),
            NewLev = min(LimitLev, CystalLev),
            NewBreakLev = partner_lib:get_break_by_lev(P#partner{lev = NewLev}),
            NewP = P#partner{lev = NewLev, break_lev = NewBreakLev, resonate_lev = OldLev, resonate_break_lev = OldBreakLev},
            NewRole = partner:do_ref_partner(Role, NewP),
            change_lev(NewRole, CystalLev, Other);
        _ ->
            ?ERR("玩家~w,名字：~w自动上阵供奉英雄阵容时失败：~w", [RoleId, Name, PartnerId]),
            change_lev(Role, CystalLev, Other)
    end.

%% @doc 请求水晶升级后的共鸣英雄总战力
-spec cystal_lev_up_power(#role{}) -> pos_integer().
cystal_lev_up_power(Role = #role{m_resonate = #m_resonate{res_list= ResList}}) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Power = calc_power_charge(Role, ResList, 0),
            {ok, Power}
    end.

calc_power_charge(_Role, [], Acc) ->
    Acc;
calc_power_charge(Role, [{_Pos, PartnerId, _CoolTime} | Others], Acc) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{bid = Bid, lev = Lev, power = OldPower} ->
            LimitLev = partner_data:get_partner_cystal_lev_limit(Bid),
            case Lev < LimitLev of
                true ->
                    NewP = P#partner{lev = Lev+1},
                    #partner{power = Power} = partner_lib:calc_attr(Role, NewP),
                    calc_power_charge(Role, Others, Acc + Power);
                _ ->
                    calc_power_charge(Role, Others, Acc + OldPower)
            end;
        _ ->
            calc_power_charge(Role, Others, Acc)
    end.



%% @doc 请求供奉阵容
-spec get_ids(#role{}) -> ok.
get_ids(#role{m_resonate = #m_resonate{res_list = List}}) ->
    [Id || {_, Id, _} <- List, Id =/= 0].


%% @doc 重新计算原力水晶最大等级（升星）
fire_cystal_max_lev(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    Fun = fun(#partner{star = Star}, {Acc1, Acc2}) ->
        if
            Star =:= 12 ->
                {Acc1+1,Acc2};
            Star =:= 13 ->
                {Acc1, Acc2+1};
            true ->
                {Acc1, Acc2}
        end
    end,
    {Num1, Num2} = lists:foldl(Fun, {0, 0}, PartnerList),
    PreLev = resonate_data:get_const(cystal_pre_lev_limit),
    MaxLev = var:get_var(Role, other, ?var_other_cystal_lev_limit, PreLev),
    LimitMaxLev = resonate_data:get_const(cystal_max_lev_limit),
    NewLev = PreLev + Num1 * resonate_data:get_const(star_add_lev_12) + Num2 * resonate_data:get_const(star_add_lev_13),
    NewRole = var:set_var(Role, other, ?var_other_cystal_lev_limit, min(LimitMaxLev, max(MaxLev, NewLev))),
    NewRole.

%% @doc 英雄升级、突破、升星、分解、回退，穿戴卸下皮肤，装备、神器、神装，天赋技能变化调用这里刷新供奉英雄的阵容
fire(Role = #role{m_resonate = #m_resonate{cystal_lev = CystalLev, list = List}}) ->
    case check_open(Role) of
        {false, _} ->
            Role;
        _ ->
            PartnerIdList = [Id ||{Id, _Lev, _Power} <- partner_lib:get_max_lev_partner(Role, 5)],
            PLev = case [partner_lib:get_partner_lev(Role, Id) || Id <- PartnerIdList] of
                       LevList = [_ | _] ->
                           lists:min(LevList);
                       _ ->
                           1
                   end,
            Fun1 = fun({_Pos, PId}) ->
                case partner_lib:get_partner(Role, PId) of
                    #partner{} ->
                        true;
                    _ ->
                        false
                end
                   end,
            Flag1 = lists:all(Fun1, List),
            Fun2 = fun(PId) ->
                lists:keymember(PId, 2, List)
                   end,
            Flag2 = lists:all(Fun2, PartnerIdList),
            Flag3 = var:get_var(Role, other, ?var_other_resonate_max_star, 0) =:= partner_lib:get_partner_star(Role, PartnerIdList),
            case Flag1 =:= false orelse Flag2 =:= false orelse Flag3 =:= false orelse CystalLev =/= PLev of
                true ->     %% 前五英雄阵容或星级发生变化、阵容中的英雄不存在、当前水晶等级和阵容最低等级不一致，才刷新供奉英雄阵容、计算晶碑属性
                    %% 是否在共鸣槽位中,是则移除
                    NRole1 = is_in_reslist(Role, PartnerIdList),
                    %% 上阵供奉阵容，重新计算水晶等级
                    NRole2 = put_list(NRole1, PartnerIdList),
                    %% 水晶等级变化，处理共鸣英雄等级
                    NRole3 = cystal_lev_change(NRole2),
                    NRole3;
                _ ->
                    Role
            end
    end.

put_list(Role = #role{m_resonate = MR = #m_resonate{cystal_lev = CystalLev}}, PartnerIdList) ->
    Fun = fun(Id, {Acc1, Acc2}) when Acc2 > 0 ->
        {lists:keystore(Acc2, 1, Acc1, {Acc2, Id}), Acc2 - 1};
        (_Id, {Acc1, Acc2}) ->
            {Acc1, Acc2}
        end,
    {NewList, _} = lists:foldl(Fun, {[], 5}, PartnerIdList),
    PreLevLimit = resonate_data:get_const(cystal_pre_lev_limit),
    ListLev = case [partner_lib:get_partner_lev(Role, Id) || {_, Id} <- NewList] of
                  LevList = [_ | _] ->
                      lists:min(LevList);
                  _ ->
                      1
              end,
    NewCystalLev = util:if_true(CystalLev >= PreLevLimit, CystalLev, ListLev),
    NRole = Role#role{m_resonate = MR#m_resonate{list = NewList, cystal_lev = NewCystalLev}},
    MaxStar = max(var:get_var(NRole, other, ?var_other_resonate_max_star, 0), partner_lib:get_partner_star(NRole, [Id || {_, Id} <- NewList])),
    NRole1 = var:set_var(NRole, other, ?var_other_resonate_max_star, MaxStar),
    {ok, NewRole} = resonate_lib:auto_calc_pos(NRole1),
    NewRole.

is_in_reslist(Role, []) ->
    Role;
is_in_reslist(Role = #role{id = RoleId, name = Name, m_resonate = MR = #m_resonate{res_list = ResList}}, [Id | Other]) ->
    Flag = var:get_var(Role, other, ?var_other_cystal_break_flag, ?false),
    case lists:keyfind(Id, 2, ResList) of
        {Pos, PartnerId, _CoolTime} when Flag =:= ?false ->     %% 水晶突破之前，从共鸣槽位补到供奉英雄阵容的，要从槽位中移除。突破之后则不用。
            case partner_lib:get_partner(Role, PartnerId) of
                P = #partner{resonate_lev = ResonateLev, resonate_break_lev = ResBreakLev} ->
                    NewResList = lists:keystore(Pos, 1, ResList, {Pos, 0, 0}),
                    NewP = P#partner{lev = ResonateLev, break_lev = ResBreakLev, resonate_lev = 0, resonate_break_lev = 0},
                    NRole1 = Role#role{m_resonate = MR#m_resonate{res_list = NewResList}},
                    NewRole = partner:do_ref_partner(NRole1, NewP),
                    info(NewRole),
                    is_in_reslist(NewRole, Other);
                _ ->
                    ?ERR("玩家~w,名字：~w自动刷新供奉英雄阵容找不到英雄：~w", [RoleId, Name, PartnerId]),
                    is_in_reslist(Role, Other)
            end;
        _ ->
            is_in_reslist(Role, Other)
    end.

%% @doc 水晶等级变化处理
-spec cystal_lev_change(#role{}) -> #role{}.
cystal_lev_change(Role = #role{m_resonate = #m_resonate{cystal_lev = CystalLev, res_list = ResList}}) ->
    case check_open(Role) of
        {false, _} ->
            Role;
        _ ->
            do_cystal_lev_change(Role, CystalLev, ResList)
    end.
do_cystal_lev_change(Role, _CystalLev, []) ->
    Role;
do_cystal_lev_change(Role, CystalLev, [{_Pos, PartnerId, _CoolTime} | Others]) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{bid = Bid, lev = Lev} when Lev =/= CystalLev ->
            LimitLev = partner_data:get_partner_cystal_lev_limit(Bid),
            NewLev = min(LimitLev, CystalLev),
            NewBreakLev = partner_lib:get_break_by_lev(P#partner{lev = NewLev}),
            NewP = P#partner{lev = NewLev, break_lev = NewBreakLev},
            NewRole = partner:do_ref_partner(Role, NewP),
            do_cystal_lev_change(NewRole, CystalLev, Others);
        _ ->
            do_cystal_lev_change(Role, CystalLev, Others)
    end.

%% 是否开启原力水晶
check_open(#role{lev = Lev}) ->
    NeedLev = resonate_data:get_const(open_lev),
    case Lev >= NeedLev of
        true -> true;
        _ -> {false, util:fbin(?T("~w级开启原力水晶"), [NeedLev])}
    end.

%% @doc 是否可被雇佣或者进入英雄库
can_employ(#role{m_resonate = #m_resonate{res_list = ResList, list = List}}, PartnerId) ->
    Flag1 = lists:keymember(PartnerId, 2, ResList),
    Flag2 = lists:keymember(PartnerId, 2, List),
    case Flag1 =:= false orelse (Flag1 =:= true andalso Flag2 =:= true) of
        true ->
            true;
        _ ->
            false
    end.

drop_artifact(Role, #partner{id = PId, lev = PLev}) ->
    {_, Lev} = partner_data:get_constant(artifact_one),
    case PLev < Lev of
        true ->
            case partner_artifact:drop(Role, PId, 1) of
                {ok, NewRole} ->
                    NewRole;
                _ ->
                    Role
            end;
        _ ->
            Role
    end.

