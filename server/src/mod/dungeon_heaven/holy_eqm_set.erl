%%----------------------------------------------------
%% 神装套装管理
%%
%% @author yzq
%%----------------------------------------------------
-module(holy_eqm_set).
-export([
    init/0
    ,push_base/1
    ,save/5
    ,apply/3
    ,buy_cell/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("holy_eqm.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").

%% 初始化
-spec init() -> #m_holy_eqm_set{}.
init() -> #m_holy_eqm_set{num = ?holy_eqm_free_cell}.

%% 推送当前基本状态
-spec push_base(#role{}) -> ok.
push_base(Role = #role{partner_bag = #partner_bag{partner_list = PL}, m_holy_eqm_set = #m_holy_eqm_set{num = Num, list = List}}) ->
    ItemToPL = item_id_to_partner_id(Role),
    CliList = to_cli(List, [], PL, ItemToPL),
    sys_conn:pack_send(25220, {Num, CliList}),
    ok.

to_cli([], L, _, _) ->
    L;
to_cli([Cell | Other], L, PL, ItemToPL) ->
    CliCell = to_cli(Cell, PL, ItemToPL),
    to_cli(Other, [CliCell | L], PL, ItemToPL).
to_cli(Cli = #holy_eqm_set_cell{list = List}, PL, ItemToPL) ->
    Fun = fun({_, ItemIdT}, Acc) ->
            case lists:keyfind(ItemIdT, 1, ItemToPL) of
                {_, ToPartnerId} ->
                    [{ToPartnerId, ItemIdT} | Acc];
                _ -> Acc
            end
        end,
    NewList = lists:foldl(Fun, [], List),
    NewPartnerId = case NewList of
        [{PartnerId, _} | _] ->
            case lists:keyfind(PartnerId, #partner.id, PL) of
                #partner{holy_eqm = HolyEqm} ->
                    HolyEqmId = [ItemIdT || #item{id = ItemIdT} <- HolyEqm],
                    CellEqmId = [ItemIdT || {_, ItemIdT} <- NewList],
                    case HolyEqmId -- CellEqmId == [] andalso CellEqmId -- HolyEqmId == [] of
                        true -> PartnerId;
                        _ -> 0
                    end;
                _ -> 0
            end;
        _ -> 0
    end,
    Cli#holy_eqm_set_cell{partner_id = NewPartnerId, list = NewList}.

%% 设置套装
-spec save(#role{}, pos_integer(), pos_integer(), bitstring(), tuple()) -> {false, bitstring()} | {ok, #role{}}.
save(Role = #role{partner_bag = #partner_bag{partner_list = PL}, m_holy_eqm_set = MHolyEqmSet = #m_holy_eqm_set{num = Num, list = List}}, CellId, PartnerId, SetName0, SetInfo) ->
    case Num >= CellId andalso CellId > 0 of
        true ->
            SetName = ?l2b([string_util:trim(?b2l(SetName0))]),
            NLen = string_util:utf8_len(SetName),
            case keyword:check(name, SetName) of
                false ->
                    {false, ?T("名字不合法")};
                _ when NLen < 1 orelse NLen > 6 ->
                    {false, ?T("名字长度不对")};
                true ->
                    ItemToPL = item_id_to_partner_id(Role),
                    Fun = fun({_, ItemIdT}, Acc) ->
                        case lists:keyfind(ItemIdT, 1, ItemToPL) of
                            {_, ToPartnerId} ->
                                [{ToPartnerId, ItemIdT} | Acc];
                            _ -> Acc
                        end
                    end,
                    NewSetInfo = lists:foldl(Fun, [], SetInfo),
                    ExistsItemId = lists:flatten([[{ItemIdT, IdT}  || {_, ItemIdT} <- CellL] || #holy_eqm_set_cell{id = IdT, list = CellL} <- List, CellId =/= IdT]),
                    case check_can_save(NewSetInfo, Role, []) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            NewList0 = clear_repeat_item(NewSetInfo, ExistsItemId, List),
                            NewHolyEqmSetCell = #holy_eqm_set_cell{id = CellId, name = SetName, partner_id = PartnerId, list = NewSetInfo},
                            NewList = lists:keystore(CellId, #holy_eqm_set_cell.id, NewList0, NewHolyEqmSetCell),
                            NRole = Role#role{m_holy_eqm_set = MHolyEqmSet#m_holy_eqm_set{list = NewList}},
                            CliList = to_cli(NewList, [], PL, ItemToPL),
                            sys_conn:pack_send(25220, {Num, CliList}),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("该方案不存在")}
    end.

%% 应用效果
-spec apply(#role{}, pos_integer(), pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
apply(Role = #role{m_holy_eqm_set = #m_holy_eqm_set{list = List}}, CellId, PartnerId) ->
    case lists:keyfind(CellId, #holy_eqm_set_cell.id, List) of
        #holy_eqm_set_cell{list = EList} ->
            case partner_holy_eqm:drop_holy_eqm(Role, PartnerId, 0) of
                {ok, Role1} ->
                    ItemToPL = item_id_to_partner_id(Role1),
                    Fun = fun({_, ItemIdT}, Acc) ->
                        case lists:keyfind(ItemIdT, 1, ItemToPL) of
                            {_, ToPartnerId} ->
                                [{ToPartnerId, ItemIdT} | Acc];
                            _ -> Acc
                        end
                    end,
                    NewEList = lists:foldl(Fun, [], EList),
                    case NewEList of
                        [_ | _] ->
                            NRole = change_set(Role1, PartnerId, NewEList),
                            push_base(NRole),
                            {ok, NRole};
                        _ ->
                            {false, ?T("为空的方案不允许装配")}
                    end;
                _ ->
                    ItemToPL = item_id_to_partner_id(Role),
                    Fun = fun({_, ItemIdT}, Acc) ->
                        case lists:keyfind(ItemIdT, 1, ItemToPL) of
                            {_, ToPartnerId} ->
                                [{ToPartnerId, ItemIdT} | Acc];
                            _ -> Acc
                        end
                    end,
                    NewEList = lists:foldl(Fun, [], EList),
                    case NewEList of
                        [_ | _] ->
                            NRole = change_set(Role, PartnerId, NewEList),
                            push_base(NRole),
                            {ok, NRole};
                        _ ->
                            {false, ?T("为空的方案不允许装配")}
                    end
            end;
        _ ->
            {false, ?T("方案不存在")}
    end.

check_can_save([], _Role, _) ->
    true;
check_can_save([{PartnerId, ItemId} | Other], Role, L) ->
    case is_holy_eqm_exists(Role, PartnerId, ItemId) of
        {true, Item = #item{type = Type}} ->
            case lists:keyfind(Type, #item.type, L) of
                false ->
                    check_can_save(Other, Role, [Item | L]);
                _ ->
                    {false, ?T("存在相同部件")}
            end;
        _ ->
            {false, ?T("找不到神装")}
    end.

%% 清除其他方案中存在该神装的部分
clear_repeat_item([], _, List) ->
    List;
clear_repeat_item([{_, ItemIdT} | Other], ExistsItemId, List) ->
    case lists:keyfind(ItemIdT, 1, ExistsItemId) of
        {_, CellId} ->
            case lists:keyfind(CellId, #holy_eqm_set_cell.id, List) of
                H = #holy_eqm_set_cell{list = CellList} ->
                    NewCellList = lists:keydelete(ItemIdT, 2, CellList),
                    NewList = lists:keystore(CellId, #holy_eqm_set_cell.id, List, H#holy_eqm_set_cell{list = NewCellList}),
                    clear_repeat_item(Other, ExistsItemId, NewList);
                _ ->
                    clear_repeat_item(Other, ExistsItemId, List)
            end;
        _ ->
            clear_repeat_item(Other, ExistsItemId, List)
    end.

is_holy_eqm_exists(Role, 0, ItemId) ->
    case package:fetch(?package_type_eqm, ItemId, Role) of
        {ok, Item = #item{}} -> {true, Item};
        _ -> false
    end;
is_holy_eqm_exists(Role, PartnerId, ItemId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        _P = #partner{holy_eqm = HolyEqm} ->
            case lists:keyfind(ItemId, #item.id, HolyEqm) of
                Item = #item{} -> {true, Item};
                _ -> false
            end;
        _ -> false
    end.

%% 替换操作
change_set(Role, 0, _) ->
    Role;
change_set(Role, _, []) ->
    Role;
change_set(Role, PartnerId, [{0, ItemId} | Other]) ->
    case partner_holy_eqm:dress_holy_eqm(Role, PartnerId, ItemId) of
        {ok, NRole} ->
            change_set(NRole, PartnerId, Other);
        _ -> %% 若没找到则继续往下走
            change_set(Role, PartnerId, Other)
    end;
change_set(Role, PartnerId, [{OldPartnerId, ItemId} | Other]) ->
    case partner_holy_eqm:drop_holy_eqm(Role, OldPartnerId, ItemId) of
        {ok, Role1} ->
            case partner_holy_eqm:dress_holy_eqm(Role1, PartnerId, ItemId) of
                {ok, Role2} ->
                    change_set(Role2, PartnerId, Other);
                _ ->
                    change_set(Role, PartnerId, Other)
            end;
        _ ->
            change_set(Role, PartnerId, Other)
    end.

%% 购买次数
-spec buy_cell(#role{}) -> {false, bitstring(), pos_integer()} | {ok, #role{}, pos_integer()}.
buy_cell(Role = #role{m_holy_eqm_set = MHolyEqmSet = #m_holy_eqm_set{num = Num, buy_num = BuyNum}}) ->
    case partner_holy_eqm_data:buy_holy_set_loss(Num + 1) of
        LossCfg = [_ | _] ->
            Loss = format:val_to_loss(LossCfg, buy_cell),
            case role_gain:do_notice(Role, Loss) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg, Num};
                {ok, Role1} ->
                    NRole = Role1#role{m_holy_eqm_set = MHolyEqmSet#m_holy_eqm_set{num = Num + 1, buy_num = BuyNum + 1}},
                    log:log_gain(Loss, Role, NRole, ?LS("神装管理"), util:fbin(?T("第~w次购买格子"), [BuyNum + 1])),
                    {ok, NRole, Num + 1}
            end;
        _ ->
            {false, ?T("达到了购买上限")}
    end.

%% 找出当前神装ID对应的位置
%% todo 最好考虑性能优化
item_id_to_partner_id(#role{partner_bag = #partner_bag{partner_list = PL}, p_eqm = #package{items = Items}}) ->
    ItemToPL = to_partner_id(PL, []),
    ItemToPackage = to_package_id(Items, []),
    ItemToPL ++ ItemToPackage.

to_partner_id([], L) ->
    L;
to_partner_id([#partner{holy_eqm = []} | Other], L) ->
    to_partner_id(Other, L);
to_partner_id([#partner{id = PId, holy_eqm = HolyEqm} | Other], L) ->
    AddL = [{ItemId, PId} || #item{id = ItemId} <- HolyEqm],
    NewL = AddL ++ L,
    to_partner_id(Other, NewL).

to_package_id([], L) ->
    L;
to_package_id([#item{id = ItemId, type = Type} | Other], L) when Type == ?item_type_partner_earrings orelse Type == ?item_type_partner_ring
    orelse Type == ?item_type_partner_necklace orelse Type == ?item_type_partner_bracelet->
    to_package_id(Other, [{ItemId, 0} | L]);
to_package_id([_| Other], L) ->
    to_package_id(Other, L).