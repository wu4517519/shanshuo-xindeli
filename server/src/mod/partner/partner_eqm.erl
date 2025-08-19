%%----------------------------------------------------
%% "英雄装备"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_eqm).
-export([
    login/1
    ,compound/3
    ,auto_compound/3
    ,auto_compound_preview/3
    ,push_compound_logs/1
    ,dress_eqm/3
    ,drop_eqm/3
%%    ,enchant_eqm/3
%%    ,auto_enchant_eqm/3
    ,gen_eqm_item/1
    ,eqm_attr/1
    ,push_partner_eqm/1
    ,push_gain/4
    ,get_set_attr/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("log.hrl").
-include("vip.hrl").
-include("assets.hrl").

%% @doc 登录处理
-spec login(#role{}) -> #role{}.
login(Role) ->
    Role.

%% @doc 套装属性
-spec get_set_attr(#partner{}) -> list().
get_set_attr(#partner{eqm = Eqms}) ->
    get_set_attr(lists:reverse(lists:keysort(#item.set_id, Eqms)));
get_set_attr([]) -> [];
get_set_attr(Eqms = [_ | _]) ->
    %% 1,从高星开始计算出套装属性，并记录已计算的套装数量，如果当前套装数量小于已计算的套装数量 则不额外计算属性
    Fun1 = fun(#item{set_id = SetT}, {AccAttrs, CalcNum}) ->
        Temp = [I || I = #item{set_id = SetTemp}<- Eqms, SetTemp >= SetT],
        NumT = length(Temp),
        case NumT > CalcNum of
            true ->
                AddAttr = partner_eqm_data:get_eqm_set_attr({SetT, NumT}),
                DelAttr = partner_eqm_data:get_eqm_set_attr({SetT, CalcNum}),
                Fun2 = fun({AttrName, DelVal}, AttrsAccT) ->  %% 技能ID
                    AddAttrListT = [{AttrNameT, AddVal} || {AttrNameT, AddVal} <- AttrsAccT, AttrNameT == AttrName],
                    AddVal2 = lists:sum([AddVal || {AttrNameT, AddVal} <- AddAttrListT]),
                    AddAttrT = AttrsAccT -- AddAttrListT,
                    [{AttrName, max(0, AddVal2 - DelVal)} | AddAttrT]
                end,
                AttrT = lists:foldl(Fun2, AddAttr, DelAttr),
                {item_lib:merge(AttrT, AccAttrs), NumT};
            _ ->
                {AccAttrs, CalcNum}
        end
    end,
    {AccAttrs, _} = lists:foldl(Fun1, {[], 0}, lists:reverse(lists:keysort(#item.set_id, Eqms))),
    AccAttrs.
%%%% @doc 套装属性
%%-spec get_set_attr(#partner{}) -> list().
%%get_set_attr(#partner{eqm = Eqms}) ->
%%    get_set_attr(Eqms, []).
%%get_set_attr([], L) -> L;
%%get_set_attr(Eqms = [#item{set_id = SetId} | _], L) ->
%%    L1 = [I || I = #item{set_id = SetT}<- Eqms, SetT == SetId],
%%    L2 = Eqms -- L1,
%%    Num = length(L1),
%%    Attr = partner_eqm_data:get_eqm_set_attr({SetId, Num}),
%%    get_set_attr(L2, item_lib:merge(L, Attr)).

%% @doc 装备合成
-spec compound(#role{}, pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
compound(Role = #role{misc_ext = MiscExt}, BaseId, Num) ->
    case partner_eqm_data:get_compound(BaseId) of
        #{expend := Loss0 = [_ | _]} ->
            Loss1 = [{Bid,Val * Num} || {Bid, Val} <- Loss0],
            Loss = format:val_to_loss(Loss1, eqm_compound),
            Gain = format:val_to_gain([{BaseId, Num}], eqm_compound),
            GL = Loss ++ Gain,
            case role_gain:do_notice(Role, GL) of
                {ok, Role1} ->
                    Logs = maps:get(eqm_logs, MiscExt, []),
                    Log = {[{BaseId,Num}], date:unixtime(), list_util:keyfind(?assets_coin, Loss1, 0)},
                    NewLogs = lists:sublist([Log | Logs], 10),
                    NewMiscExt = maps:put(eqm_logs, NewLogs, MiscExt),
                    NRole = Role1#role{misc_ext = NewMiscExt},
                    log:log_gain(GL, Role, NRole, ?LS("装备合成"), util:fbin("装备bid:~w,num:~w", [BaseId, Num])),
                    {ok, role_trigger:fire([#evt_eqm_compound{}, #evt_equipment_compound{count = Num}], NRole)};
                 {false, #gain{msg = Msg}} ->
                     {false, Msg};
                 {false, #loss{msg = Msg}} ->
                     {false, Msg}
            end;
        _ ->
            {false, ?T("本装备不能合成")}
     end.

%% @doc 合成日志推送
-spec push_compound_logs(#role{}) -> ok.
push_compound_logs(#role{misc_ext = MiscExt}) ->
    Logs = maps:get(eqm_logs, MiscExt, []),
    sys_conn:pack_send(11082, {Logs}),
    ok.

%% @doc 一键合成预览
-spec auto_compound_preview(#role{}, pos_integer(), pos_integer()) -> tuple().
auto_compound_preview(Role, BaseId, _Num) ->
    case partner_eqm_data:get_compound(BaseId) of
        #{expend := [_ | _], first_id := FirstId} ->
            case calc_auto_compound(FirstId, Role, BaseId, #{loss => [], items => [], coin => 0, msg => <<>>, code => 0}) of 
                #{items := [], code := Code} ->
                    {Code, 0, []};
                #{items := Items0, loss := Loss0, coin := Coin} ->
                    {_Loss, Items} = merge_auto_compound(Loss0, [], Items0),
                    {0, Coin, Items} 
            end;
        _ ->
            {3, 0, []}
    end.

%% @doc 自动合成处理
-spec auto_compound(#role{}, pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
auto_compound(Role = #role{lev = Lev, m_vip = #m_vip{lev = VipLev}, misc_ext = MiscExt}, BaseId, _Num) ->
    NeedLev = partner_eqm_data:get_constant(synthesis_character_lev),
    NeedVipLev = partner_eqm_data:get_constant(synthesis_vip_lev),
    case Lev >= NeedLev orelse VipLev >= NeedVipLev of 
        true ->
            case partner_eqm_data:get_compound(BaseId) of
                #{expend := [_ | _], first_id := FirstId} ->
                    case calc_auto_compound(FirstId, Role, BaseId, #{loss => [], items => [], coin => 0, msg => <<>>, code => 0}) of 
                        #{loss := [], msg := Msg} ->
                            {false, Msg};
                        #{items := Items0, coin := Coin, loss := Loss0} ->
                            {Loss, Items} = merge_auto_compound(Loss0, [], Items0),
                            ?DEBUG("Loss:~w  Items:~w new_loss=~w new_items=~w", [Loss0, Items0, Loss, Items]),
                            LossL = format:val_to_loss(Loss, eqm_auto_compound),
                            GainL = format:val_to_gain(Items, eqm_auto_compound),
                            GL = LossL ++ GainL,
                            case role_gain:do_notice(Role, GL) of
                                {ok, Role1} ->
                                    Logs = maps:get(eqm_logs, MiscExt, []),
                                    Log = {Items, date:unixtime(), Coin},
                                    NewLogs = lists:sublist([Log | Logs], 10),
                                    NewMiscExt = maps:put(eqm_logs, NewLogs, MiscExt),
                                    NRole = Role1#role{misc_ext = NewMiscExt},
                                    log:log_gain(GL, Role, NRole, ?LS("装备一键合成"), util:fbin("装备bid:~w,get_items=~w", [BaseId, Items])),
                                    TotalNum = lists:sum([N || {_, N} <- Items0]),
                                    {ok, role_trigger:fire([#evt_eqm_compound{}, #evt_equipment_compound{count = TotalNum}], NRole)};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end
                    end;
                _ ->
                    {false, ?T("本装备不能合成")}
            end;
        _ ->
            {false, util:fbin(?T("人物~w级或VIP达到~w级开启"), [NeedLev, NeedVipLev])}
    end.
merge_auto_compound([], Loss, Items) ->
    {Loss, Items};
merge_auto_compound([{Bid, V} | T], Loss, Items) ->
    case lists:keyfind(Bid, 1, Items) of 
        {Bid, V} ->
            merge_auto_compound(T, Loss, lists:keydelete(Bid, 1, Items));
        {Bid, GetV} when GetV > V ->
            merge_auto_compound(T, Loss, lists:keyreplace(Bid, 1, Items, {Bid, GetV - V}));
        {Bid, GetV} ->
            merge_auto_compound(T, [{Bid, V - GetV} | Loss], lists:keydelete(Bid, 1, Items));
        false ->
            merge_auto_compound(T, [{Bid, V} | Loss], Items) 
    end.
calc_auto_compound(NextId, Role, BaseId, Calc = #{loss := Loss, items := Items, coin := Coin}) ->
    case partner_eqm_data:get_compound(NextId) of
        #{expend := Loss1, next_id := NewNextId} ->
            case calc_auto_compound_loss(Loss1, Role, 99999, Calc) of 
                {ok, N, _Calc} ->
                    NewCoin = list_util:keyfind(?assets_coin, Loss1, 0) * N + Coin,
                    NewItems = [{NextId, N} | Items],
                    Loss2 = [{Bid, V * N} || {Bid, V} <- Loss1],
                    NewLoss = item_lib:merge(Loss2, Loss),
                    NewCalc = Calc#{loss := NewLoss, items := NewItems, coin := NewCoin},
                    ?DEBUG("bid=~w n:~w calc=~w", [NextId, N, NewCalc]),
                    case NextId =:= BaseId orelse NewNextId =:= NextId of 
                        true ->
                            NewCalc;
                        _ ->
                            calc_auto_compound(NewNextId, Role, BaseId, NewCalc) 
                    end;
                {false, Code, Reason} ->
                    NewCalc = Calc#{code := Code, msg := Reason},
                    case NextId =:= BaseId orelse NewNextId =:= NextId orelse Code =:= 1 of 
                        true ->
                            NewCalc;
                        _ ->
                            calc_auto_compound(NewNextId, Role, BaseId, NewCalc) 
                    end
            end;
        _ ->
            Calc 
    end.
calc_auto_compound_loss([], _Role, N, Calc) ->
    {ok, N, Calc};
calc_auto_compound_loss([{?assets_coin, Val} | T], Role = #role{assets = #assets{coin = HasCoin}}, N, Calc = #{coin := Coin}) ->
    NewN = min(N, (HasCoin - Coin) div Val),
    case NewN < 1 of 
        true ->
            {false, 1, ?T("金币不足，无法一键合成该装备")};
        false ->
            calc_auto_compound_loss(T, Role, NewN, Calc#{coin := Coin + Val * NewN}) 
    end;
calc_auto_compound_loss([{Bid, Val} | T], Role, N, Calc = #{loss := Loss, items := Items}) ->
    Num = list_util:keyfind(Bid, Loss, 0),
    OutNum = list_util:keyfind(Bid, Items, 0),
    {_Items, HasNum} = package:count(by_base_id, Bid, Role#role.p_eqm),
    NewN = min(N, (HasNum + OutNum - Num) div Val),
    case NewN < 1 of 
        true ->
            {false, 2, ?T("暂时无法合成任何装备")};
        false ->
            NewLoss = lists:keystore(Bid, 1, Loss, {Bid, Num + Val * NewN}),
            calc_auto_compound_loss(T, Role, NewN, Calc#{loss := NewLoss}) 
    end.

%% @doc 穿戴装备
-spec dress_eqm(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
dress_eqm(Role = #role{p_eqm = #package{items = Items}, partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, 0) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        Partner = #partner{eqm = Eqm, lev = PLev} ->
            case do_auto_dress_eqm(?all_partner_eqm_type, Eqm, Items, [], [], PLev, Partner) of
                {Eqm, [], [], _P} ->
                    {false, ?T("没有更强力的装备可更换")};
                {NEqm, AddItem, DelItem, NPartner} ->
                    NewPartner = partner_lib:calc_attr(Role, NPartner#partner{eqm = NEqm}),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                    NRole0 = Role#role{partner_bag = NewPB},
                    NRole = partner_lib:ref_formation_attr(NRole0, PartnerId),
                    NewRole = role_trigger:fire([#evt_partner_eqm{}, #evt_stone_all_lv{}], NRole),
                    do_ref_eqm_item(NewRole, DelItem, AddItem, NewPartner)
            end
    end;
dress_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, ItemId) ->
    case check_dress_eqm(Role, PartnerId, ItemId) of
        {false, Msg} ->
            {false, Msg};
        {ok, Partner = #partner{eqm = Eqm}, Item = #item{type = Type}} ->
            case lists:keyfind(Type, #item.type, Eqm) of
                false ->
                    NewEqm = [Item|Eqm],
                    NewPartner = partner_lib:calc_attr(Role, Partner#partner{eqm = NewEqm}),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                    NRole0 = Role#role{partner_bag = NewPB},
                    NRole = partner_lib:ref_formation_attr(NRole0, PartnerId),
                    NewRole = role_trigger:fire([#evt_partner_eqm{}, #evt_stone_all_lv{}], NRole),
                    do_ref_eqm_item(NewRole, [Item], [], NewPartner);
                OldItem ->
                    {NewItem, AddItem} = {eqm_attr(Item), eqm_attr(OldItem)},
                    NewEqm = lists:keystore(Type, #item.type, Eqm, NewItem),
                    NewPartner = partner_lib:calc_attr(Role, Partner#partner{eqm = NewEqm}),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                    NRole0 = Role#role{partner_bag = NewPB},
                    NRole = partner_lib:ref_formation_attr(NRole0, PartnerId),
                    NewRole = role_trigger:fire([#evt_partner_eqm{}, #evt_stone_all_lv{}], NRole),
                    do_ref_eqm_item(NewRole, [Item], [AddItem], NewPartner)
            end
    end.

%% @doc 脱下装备
-spec drop_eqm(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
drop_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, 0) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        #partner{eqm = []} ->
            {false, ?T("暂无可卸下装备")};
        Partner = #partner{eqm = Eqms} ->
            AddEqm = [{Bid, 1, 1}||#item{base_id = Bid}<- Eqms],
            Gain = [#gain{label = item_base_id_to_eqm_bag, val = AddEqm, flag = change}],
            case role_gain:do(Role, Gain) of
                {false, #loss{msg = Msg}} -> {false, Msg};
                {false, #gain{msg = Msg}} -> {false, Msg};
                {ok, NRole} ->
                    NPartner = Partner#partner{eqm = []},
                    log:log_gain(Gain, Role, NRole, ?log_partner_eqm, util:fbin("装备卸下, 伙伴id:~w", [PartnerId])),
                    NewPartner = partner_lib:calc_attr(NRole, NPartner),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                    NRole0 = NRole#role{partner_bag = NewPB},
                    NRole2 = partner_lib:ref_formation_attr(NRole0, PartnerId),
                    push_partner_eqm(NewPartner),
                    NRole3 = cystal_resonate:fire(NRole2),
                    NewRole = role_trigger:fire(#evt_partner_eqm{}, NRole3),
                    {ok, NewRole};
                _ ->
                    {false, ?T("操作失败")}
            end
    end;
drop_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, ItemId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        #partner{eqm = []} ->
            {false, ?T("没有可卸下的装备哦")};
        Partner = #partner{eqm = Eqms} ->
            case lists:keytake(ItemId, #item.id, Eqms) of
                {value, #item{base_id = BaseId}, Other} ->
                    Gain = [#gain{label = item_base_id_to_eqm_bag, val = [{BaseId, 1, 1}], flag = change}],
                    case role_gain:do(Role, Gain) of
                        {false, #loss{msg = Msg}} -> {false, Msg};
                        {false, #gain{msg = Msg}} -> {false, Msg};
                        {ok, NRole} ->
                            NPartner = Partner#partner{eqm = Other},
                            log:log_gain(Gain, Role, NRole, ?log_partner_eqm, util:fbin("装备卸下, 伙伴id:~w, 部位:~w", [PartnerId, ItemId])),
                            NewPartner = partner_lib:calc_attr(NRole, NPartner),
                            NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                            NRole0 = NRole#role{partner_bag = NewPB},
                            NRole2 = partner_lib:ref_formation_attr(NRole0, PartnerId),
                            push_partner_eqm(NewPartner),
                            NRole3 = cystal_resonate:fire(NRole2),
                            NewRole = role_trigger:fire(#evt_partner_eqm{}, NRole3),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("操作失败")}
                    end;
                _ ->
                    {false, ?T("找不到该装备")}
            end
    end.

%%%% @doc 精炼装备
%%-spec enchant_eqm(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
%%enchant_eqm(Role = #role{p_eqm = PEqm = #package{items = Eqms}}, 0, ItemId) ->
%%    case lists:keyfind(ItemId, #item.id, Eqms) of
%%        false -> {false, ?T("找不到该装备")};
%%        Item ->
%%            case do_enchant_eqm(Role, Item) of
%%                {false, Msg} ->
%%                    {false, Msg};
%%                {NRole, NewItem} ->
%%                    NewEqms = lists:keystore(ItemId, #item.id, Eqms, NewItem),
%%                    NewPEqm = PEqm#package{items = NewEqms},
%%                    NewRole = NRole#role{p_eqm = NewPEqm},
%%                    push_gain([], [], [NewItem], NewRole),
%%                    {ok, NewRole}
%%            end
%%    end;
%%enchant_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerLists}}, PartnerId, ItemId) ->
%%    case lists:keyfind(PartnerId, #partner.id, PartnerLists) of
%%        false -> {false, ?T("找不到该英雄")};
%%        Partner = #partner{eqm = Eqms} ->
%%            case lists:keyfind(ItemId, #item.id, Eqms) of
%%                false -> {false, ?T("找不到该装备")};
%%                Item ->
%%                    case do_enchant_eqm(Role, Item) of
%%                        {false, Msg} ->
%%                            {false, Msg};
%%                        {NRole, NewItem} ->
%%                            NewEqms = lists:keystore(ItemId, #item.id, Eqms, NewItem),
%%                            NewPartner = partner_lib:calc_attr(Role, Partner#partner{eqm = NewEqms}),
%%                            NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerLists, NewPartner)},
%%                            NewRole0 = NRole#role{partner_bag = NewPB},
%%                            NewRole1 = partner_lib:ref_formation_attr(NewRole0, PartnerId),
%%                            NewRole = role_trigger:fire(#evt_partner_enchant_eqm{count = 1}, NewRole1),
%%                            push_partner_eqm(NewPartner),
%%                            {ok, NewRole}
%%                    end
%%            end
%%    end.
%%
%%%% @doc 一键精炼装备
%%-spec auto_enchant_eqm(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
%%auto_enchant_eqm(Role = #role{lev = Lev, partner_bag = PB = #partner_bag{partner_list = PartnerLists}}, PartnerId, Count) ->
%%    case partner_lib:get_partner(Role, PartnerId) of
%%        false -> {false, ?T("找不到该英雄")};
%%        Partner = #partner{eqm = Eqms} ->
%%            case do_auto_enchant_eqm(Role, list_util:mkeysort2([{s, #item.enchant}, {s, #item.base_id}], Eqms), Lev, Count*length(Eqms)) of
%%                {false, Msg} -> {false, Msg};
%%                {NRole, NEqms} ->
%%                    NewEqms = [eqm_attr(Temp)||Temp<-NEqms],
%%                    NewPartner = partner_lib:calc_attr(Role, Partner#partner{eqm = NewEqms}),
%%                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerLists, NewPartner)},
%%                    NewRole0 = NRole#role{partner_bag = NewPB},
%%                    NewRole1 = partner_lib:ref_formation_attr(NewRole0, PartnerId),
%%                    NewRole = role_trigger:fire(#evt_partner_enchant_eqm{count = Count}, NewRole1),
%%                    push_partner_eqm(NewPartner),
%%                    {ok, NewRole}
%%            end
%%    end.

%% @doc 通过Bid生成包含属性的item
-spec gen_eqm_item(integer()) -> false | {true, #item{}}.
gen_eqm_item(ItemBid) ->
    case is_partner_eqm(ItemBid) of
        false -> false;
        true ->
            {ok, [Item]} = item:make(ItemBid, 1, 1),
            {true, eqm_attr(Item)}
    end.

%% @doc 是否英雄装备
is_partner_eqm(ItemBid) ->
    case item_data:get(ItemBid) of
        #item_base{type = Type} ->
            case lists:member(Type, ?all_partner_eqm_type) of
                true -> true;
                _ -> false
            end;
        _ -> false
    end.

%% 计算装备精炼属性 (装备属性修改时 装备基础评分改变 在这里进行修复)
eqm_attr(Item = #item{base_id = BaseId, main_attr = MainAttrT, type = Type, enchant = Enchant}) ->
    MainAttr =
    case item_data:get(BaseId) of
        #item_base{ext = Ext} ->
            case lists:keyfind(main_attr, 1, Ext) of
                false -> MainAttrT;
                {_, MainAttrTemp} -> MainAttrTemp
            end;
        _ -> MainAttrT
    end,
    Score = partner_lib:get_eqm_score(MainAttr),
    case partner_eqm_data:get_eqm_refine({Type, Enchant}) of
        undefined ->
            AllScore = partner_lib:get_eqm_score(MainAttr),
            Item#item{attr = [], all_score = AllScore, score = Score};
        {_, Attr, _} ->
            AllScore = partner_lib:get_eqm_score(Attr++MainAttr),
            Item#item{attr = Attr, main_attr = MainAttr, all_score = AllScore, score = Score}
    end.

%%%% 强化装备
%%do_enchant_eqm(Role = #role{lev = Lev}, Item = #item{type = Type, enchant = EnchantLev}) ->
%%    RoleLimitLev = Lev,
%%    case RoleLimitLev=< EnchantLev of
%%        false ->
%%            case partner_eqm_data:get_eqm_refine({Type, EnchantLev+1}) of
%%                {Expend, _, _} ->
%%                    Loss = format:val_to_loss(Expend, enchant_eqm),
%%                    case role_gain:do(Role, Loss) of
%%                        {ok, NRole} ->
%%                            log:log_gain(Loss, Role, NRole, ?log_partner_eqm, util:fbin("装备精炼, 部位:~w, 装备bid:~w, 原装备精炼等级:~w", [Type, Item#item.base_id, EnchantLev])),
%%                            NewItem = eqm_attr(Item#item{enchant = EnchantLev+1}),
%%                            {NRole, NewItem};
%%                        {false, #loss{msg = Msg}} ->
%%                            {false, Msg};
%%                        _ ->
%%                            {false, ?T("精炼石不足")}
%%                    end;
%%                _ ->
%%                    {false, ?T("强化等级已满")}
%%            end;
%%        _ ->
%%            {false, ?T("精炼等级不能超过角色等级")}
%%    end.

%%%% 一键强化
%%do_auto_enchant_eqm(Role, ItemList, Lev, Count) ->
%%    do_auto_enchant_eqm(Role, ItemList, Lev, Count, 0, []).
%%do_auto_enchant_eqm(_Role, [#item{enchant = Enchant}|_], Lev, _Count, _DoCount, L) when Lev =< Enchant andalso L == [] ->
%%    {false, ?T("精炼等级不能超过角色等级")};
%%do_auto_enchant_eqm(_Role, [], _Lev, _Count, _DoCount, _L) ->
%%    {false, ?T("没有可精炼的装备")};
%%do_auto_enchant_eqm(Role, [Item = #item{enchant = Enchant}|ItemList], Lev, _Count, _DoCount, _L) when Lev =< Enchant ->
%%    {Role, [Item|ItemList]};
%%do_auto_enchant_eqm(Role, L, _Lev, Count, DoCount, _L) when DoCount >= Count ->
%%    {Role, L};
%%do_auto_enchant_eqm(Role, [Item = #item{id = Id, enchant = Enchant}|ItemList], Lev, Count, DoCount, L) ->
%%    case do_enchant_eqm(Role, Item) of
%%        {false, Msg} when L == [] -> {false, Msg};
%%        {false, _Msg} -> {Role, [Item|ItemList]};
%%        {NRole, NItem} ->
%%            do_auto_enchant_eqm(NRole, list_util:mkeysort2([{s, #item.enchant}, {s, #item.base_id}], [NItem|ItemList]), Lev, Count, DoCount+1, [{Id, Enchant}|L])
%%    end.


%% 装备穿戴通知客户端
push_gain(Add, Del, Update, Role) ->
    package:push_gain([{?package_type_eqm, Add, Del, Update}], Role),
    ok.

%% 获得/失去装备处理
do_ref_eqm_item(Role, Del, Add, NewPartner) ->
    Loss = [#loss{label = item_base_id_from_eqm, val = [{Id, 1}|| #item{base_id = Id} <- Del]}],
    Gain = [#gain{label = item_base_id_to_eqm_bag, val = [{Id2, 1, 1}|| #item{base_id = Id2} <- Add], flag = change}],
    case role_gain:do(Role, Loss ++ Gain) of
        {false, #loss{msg = Msg}} -> {false, Msg};
        {false, #gain{msg = Msg}} -> {false, Msg};
        {ok, NRole} ->
            push_partner_eqm(NewPartner),
            NRole1 = cystal_resonate:fire(NRole),
            {ok, NRole1};
        _ ->
            {false, ?T("操作失败")}
    end.

%% @doc 推送装备变化
-spec push_partner_eqm(#partner{}) -> ok.
push_partner_eqm(#partner{id = Id, power = Power, all_attr = Attr, eqm = Eqm}) ->
    PushEqm = [to_push_item(E)||E<-Eqm],
    sys_conn:pack_send(11012, {Id, Power, Attr, PushEqm}),
    ok.

to_push_item(I = #item{main_attr = MainAttr, attr = Attr}) ->
    PushMainAttr = [{attr_data:attr_atom2id(K), V}||{K, V}<-MainAttr],
    PushAttr = [{attr_data:attr_atom2id(K), util:uceil(V*1000)}||{K, V}<-Attr],
    I#item{main_attr = PushMainAttr, attr = PushAttr}.

%% 一键穿戴
do_auto_dress_eqm([], Eqm, _Items, AddItem, DelItem, _PLev, Partner) ->
    {Eqm, AddItem, DelItem, Partner};
do_auto_dress_eqm(_, Eqm, [], AddItem, DelItem, _PLev, Partner) ->
    {Eqm, AddItem, DelItem, Partner};
do_auto_dress_eqm([Pos|PartnerEqmType], Eqm, Items, AddItems, DelItems, PLev, Partner) ->
    case lists:keyfind(Pos, #item.type, Eqm) of
        false -> 
            List = get_can_dress_eqms(Items, PLev, Pos),
            case List of
                [Temp|_] ->
                    NewEqm = lists:keystore(Pos, #item.type, Eqm, Temp),
                    do_auto_dress_eqm(PartnerEqmType, NewEqm, lists:delete(Temp, Items), AddItems, [Temp|DelItems], PLev, Partner);
                _ ->
                    do_auto_dress_eqm(PartnerEqmType, Eqm, Items, AddItems, DelItems, PLev, Partner)
            end;
        OldItem = #item{all_score = AllSorce, score = Sorce, enchant = Enchant} ->
            List = get_can_dress_eqms(Items, PLev, Pos),
            List1 = lists:reverse(lists:keysort(#item.all_score, [I||I = #item{all_score = ASorceT}<-List, ASorceT>AllSorce])),
            List2 = lists:reverse(lists:keysort(#item.score, [I||I = #item{score = SorceT}<-List, SorceT>Sorce])),
            case List1 == [] andalso List2 == [] of
                true ->
                    do_auto_dress_eqm(PartnerEqmType, Eqm, Items, AddItems, DelItems, PLev, Partner);
                _ ->
                    Temp = #item{enchant = EnchantT} =
                        case List1 of
                            [T1|_] -> T1;
                            _ ->
                                [T2|_] = List2,
                                T2
                        end,
                    {NewItemT, AddItemT} =
                        case Enchant>EnchantT of
                            true -> 
                                {Temp#item{enchant = Enchant}, OldItem#item{enchant = EnchantT}};
                            _ ->
                                {Temp, OldItem}
                        end,
                    {NewItem, AddItem} = {eqm_attr(NewItemT), eqm_attr(AddItemT)},
                    NewEqm = lists:keystore(Pos, #item.type, Eqm, NewItem),
                    NewItems = [AddItem|lists:delete(Temp, Items)],
                    do_auto_dress_eqm(PartnerEqmType, NewEqm, NewItems, [AddItem|AddItems], [Temp|DelItems], PLev, Partner)
            end
    end.
get_can_dress_eqms(Items, _PLev, Type) ->
    Fun = fun(I = #item{type = TypeT}, Acc) ->
                  case TypeT == Type of
                      true ->
                          [I|Acc];
                      _ ->
                          Acc
                  end
          end,
    ListT = lists:foldl(Fun, [], Items),
    lists:reverse(lists:keysort(#item.all_score, ListT)).

%% 检查能否穿戴
check_dress_eqm(Role, PartnerId, ItemId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        Partner = #partner{lev = PLev} ->
            case package:fetch(?package_type_eqm, ItemId, Role) of
                false -> 
                    {false, ?T("找不到该装备")};
                {ok, Item = #item{base_id = BaseId, type = Type}} ->
                    case lists:member(Type, ?all_partner_eqm_type) of
                        true ->
                            case item_data:get(BaseId) of
                                #item_base{lev = NeedLev} when PLev>= NeedLev ->
                                    {ok, Partner, Item};
                                _ ->
                                    {false, ?T("等级不足")}
                            end;
                        _ ->
                            {false, ?T("该物品不是装备")}
                    end
            end
    end.
