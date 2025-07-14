%%----------------------------------------------------
% 物品杂项处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(item_misc).
-export([
    sell_info/3
    ,sell/3
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("package.hrl").
-include("partner.hrl").
-include("trigger.hrl").
-include("log.hrl").

%% @doc 计算出售获得
-spec sell_info(#role{}, pos_integer(), [{pos_integer(), pos_integer(), pos_integer()}]) -> list().
sell_info(#role{p_eqm = #package{items = Eqms}}, ?package_type_eqm, SellList) when SellList =/= [] ->
    Fun = fun({Id, _Bid, Num}, Acc) ->
        case lists:keyfind(Id, #item.id, Eqms) of
            #item{base_id = Bid, quantity = Q} when Q >= Num ->
                case item_data:get(Bid) of
                    #item_base{value = ValueT} ->
                        Value = [{K, V * Num}||{K, V} <- ValueT],
                        item_lib:merge(Value, Acc);
                    _ ->
                        ?ERR("物品不存在:~w", [{Id, Bid, Num}]),
                        Acc
                end;
            _ -> Acc
        end
    end,
    lists:foldl(Fun, [], SellList);
sell_info(#role{pet_bag = #package{items = Eqms}}, ?package_type_pet, SellList) when SellList =/= [] ->
    Fun = fun({Id, _Bid, Num}, Acc) ->
        case lists:keyfind(Id, #item.id, Eqms) of
            #item{base_id = Bid, quantity = Q} when Q >= Num ->
                case item_data:get(Bid) of
                    #item_base{value = ValueT} ->
                        Value = [{K, V * Num}||{K, V} <- ValueT],
                        item_lib:merge(Value, Acc);
                    _ ->
                        ?ERR("物品不存在:~w", [{Id, Bid, Num}]),
                        Acc
                end;
            _ -> Acc
        end
    end,
    lists:foldl(Fun, [], SellList);
sell_info(#role{p_home = #package{items = Eqms}}, ?package_type_home, SellList) when SellList =/= [] ->
    Fun = fun({Id, _Bid, Num}, Acc) ->
        case lists:keyfind(Id, #item.id, Eqms) of
            #item{base_id = Bid, quantity = Q} when Q >= Num ->
                case item_data:get(Bid) of
                    #item_base{value = ValueT} ->
                        Value = [{K, V * Num}||{K, V} <- ValueT],
                        item_lib:merge(Value, Acc);
                    _ ->
                        ?ERR("物品不存在:~w", [{Id, Bid, Num}]),
                        Acc
                end;
            _ -> Acc
        end
          end,
    lists:foldl(Fun, [], SellList);
sell_info(_Role, _, _) -> [].


%% @doc 出售物品到系统
-spec sell(#role{}, pos_integer(), [{pos_integer(), pos_integer(), pos_integer()}]) -> {false, bitstring()} | {ok, #role{}}.
sell(Role = #role{p_eqm = #package{items = Eqms}}, ?package_type_eqm, SellList) when SellList =/= [] ->
    Fun = fun({Id, _Bid, Num}, {Acc1, Acc2, Acc3}) ->
                  case lists:keyfind(Id, #item.id, Eqms) of
                      false ->
                          {Acc1, Acc2, Acc3};
                      I = #item{base_id = Bid, quantity = Q} when Q >= Num ->
                          case item_data:get(Bid) of
                              #item_base{value = ValueT} ->
                                  Value = [{K, V * Num}||{K, V} <- ValueT],
                                  NewAcc2 = item_lib:merge(Value, Acc2),
                                  {[I|Acc1], NewAcc2, [{Id, Num}|Acc3]};
                              _ ->
                                  ?ERR("物品不存在:~w", [{Id, Bid, Num}]),
                                  {Acc1, Acc2, Acc3}
                          end;
                      _ ->
                          {Acc1, Acc2, Acc3}
                  end
          end,
    {Items, GainT, Shells} = lists:foldl(Fun, {[], [], []}, SellList),
    %% 判断是否有锁定的装备
    case lists:any(fun(#item{bind = Bind}) -> Bind =:= 0 end, Items) of
        true -> {false, ?T("不能卖已经锁定的装备")};
        false ->
            Loss = [#loss{label = eqm_item_id, val = Shells}],
            Gain = item_lib:merge(GainT, []),
            GL = format:val_to_gain(Gain, item_sell),
            case role_gain:do_notice(Role, GL++Loss) of
                {false, #loss{msg = Msg}} -> {false, Msg};
                {false, #gain{msg = Msg}} -> {false, Msg};
                {ok, NRole} ->
                    log:log_gain(GL ++ Loss, Role, NRole, ?log_sell, util:fbin("出售~w装备,出售列表:~w", [length(Items), Shells])),
%%                    Msg = util:format_ex(?T("成功熔炼~s件装备，获得~s"),
%%                                         [color:format({orange, length(Items)}), color:format({item, Gain})]),
                    NewRole = role_trigger:fire(#evt_eqm_sell{}, NRole),
                    {ok, NewRole, <<>>}
            end
    end;
sell(Role = #role{pet_bag = #package{items = Eqms}}, ?package_type_pet, SellList) when SellList =/= [] ->
    Fun = fun({Id, _Bid, Num}, {Acc1, Acc2, Acc3}) ->
        case lists:keyfind(Id, #item.id, Eqms) of
            false ->
                {Acc1, Acc2, Acc3};
            I = #item{base_id = Bid, quantity = Q} when Q >= Num ->
                case item_data:get(Bid) of
                    #item_base{value = ValueT} ->
                        Value = [{K, V * Num}||{K, V} <- ValueT],
                        NewAcc2 = item_lib:merge(Value, Acc2),
                        {[I|Acc1], NewAcc2, [{Id, Num}|Acc3]};
                    _ ->
                        ?ERR("物品不存在:~w", [{Id, Bid, Num}]),
                        {Acc1, Acc2, Acc3}
                end;
            _ ->
                {Acc1, Acc2, Acc3}
        end
          end,
    {Items, GainT, Shells} = lists:foldl(Fun, {[], [], []}, SellList),
    %% 判断是否有锁定的装备
    case lists:any(fun(#item{bind = Bind}) -> Bind =:= 0 end, Items) of
        true -> {false, ?T("不能卖已经锁定的装备")};
        false ->
            Loss = [#loss{label = pet_item_id, val = Shells}],
            Gain = item_lib:merge(GainT, []),
            GL = format:val_to_gain(Gain, item_sell),
            case role_gain:do_notice(Role, GL++Loss) of
                {false, #loss{msg = Msg}} -> {false, Msg};
                {false, #gain{msg = Msg}} -> {false, Msg};
                {ok, NRole} ->
                    log:log_gain(GL ++ Loss, Role, NRole, ?log_sell, util:fbin("出售萌宠道具~w, 出售列表:~w", [length(Items), Shells])),
                    NewRole = role_trigger:fire(#evt_eqm_sell{}, NRole),
                    {ok, NewRole, <<>>}
            end
    end;
sell(Role = #role{p_bag = PBag}, Type = ?package_type_bag, SellList = [_ | _]) ->
    case make_sale_items(SellList, PBag, Role, [], []) of
        {ok, LossValL, GainValL} ->
            Gains = format:val_to_gain(item_lib:merge(GainValL, []), make_sell_item),
            GL = [#loss{label = item_id, val = LossValL, flag = del_sell_items} | Gains],
            ?DEBUG("[~ts]出售物品:~w, 获得:~w", [Role#role.name, LossValL, GainValL]),
            case role_gain:do_notice(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_sell, util:fbin("出售物品[背包类型:~w][出售列表:~w]", [Type, SellList])),
                    NewRole = sprite_formation:clear_up_sprites(NRole, SellList),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} -> {false, Msg};
                {false, #gain{msg = Msg}} -> {false, Msg};
                Err ->
                    ?ERR("[~ts]背包道具[SellList:~w]出售失败:~w", [Role#role.name, SellList, Err]),
                    {false, ?T("道具出售失败")}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
sell(Role = #role{p_home = PHome}, Type = ?package_type_home, SellList = [_ | _]) ->
    case make_sale_items(SellList, PHome, Role, [], []) of
        {ok, LossValL, GainValL} ->
            Gains = format:val_to_gain(item_lib:merge(GainValL, []), make_sell_item),
            GL = [#loss{label = home_item_id, val = LossValL, flag = del_sell_items} | Gains],
            ?DEBUG("[~ts]出售物品:~w, 获得:~w", [Role#role.name, LossValL, GainValL]),
            case role_gain:do_notice(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_sell, util:fbin("出售物品[背包类型:~w][出售列表:~w]", [Type, SellList])),
                    {ok, NRole};
                {false, #loss{msg = Msg}} -> {false, Msg};
                {false, #gain{msg = Msg}} -> {false, Msg};
                Err ->
                    ?ERR("[~ts]背包道具[SellList:~w]出售失败:~w", [Role#role.name, SellList, Err]),
                    {false, ?T("道具出售失败")}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
sell(_Role, _Storage, _SellList) ->
    {false, ?T("物品不存在")}.

%% @doc 创建道具出售损益
make_sale_items([], _Package, _Role, LAcc, GAcc) -> {ok, LAcc, GAcc};
make_sale_items([{Id, ArgBid, Num} | Rest], Package, Role, LAcc, GAcc) ->
    case package:find(by_id, Id, Package) of
        {ok, #item{base_id = Bid, quantity = Q}} when Q >= Num ->
            case item_data:get(Bid) of
                #item_base{value = Value = [_ | _], name = Name} ->
                    AddL = [{Label, Val * Num} || {Label, Val} <- Value],
                    case length(Value) =:= length(AddL) of
                        true ->
                            NewLAcc = [{Id, Num} | LAcc],
                            NewGAcc = AddL ++ GAcc,
                            make_sale_items(Rest, Package, Role, NewLAcc, NewGAcc);
                        _ ->
                            {false, util:fbin(?T("~ts价值有误"), [Name])}
                    end;
                #item_base{name = Name} ->
                    {false, util:fbin(?T("~ts不可出售"), [Name])}
            end;
        {ok, #item{base_id = Bid}} ->
            #item_base{name = Name} = item_data:get(Bid),
            {false, util:fbin(?T("~ts数量不足~w个"), [Name, Num])};
        _ ->
            case item_data:get(ArgBid) of
                #item_base{name = Name} ->
                    {false, util:fbin(?T("~ts不在背包里"), [Name])};
                _ ->
                    {false, ?T("无法出售未知物品")}
            end
    end;
make_sale_items(_Unkown, _Package, _Role, _LAcc, _GAcc) ->
    {false, ?T("道具出售的参数有误")}.
