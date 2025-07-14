%%----------------------------------------------------
%% 道具分享
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(item_share).
-export([
    share/4
    ,look_share/2
]).
-include("common.hrl").
-include("role.hrl").
-include("package.hrl").
-include("item.hrl").
-include("partner.hrl").

%% @doc 分享道具
-spec share(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, binary()} | ok.
share(Role, Type, Id, PartnerId) ->
    case check_item(Role, Type, Id, PartnerId) of
        {false, Msg} ->
            {false, Msg};
        {ok, Item = #item{base_id = Bid, quantity = Count}} ->
            ShareId = say_mgr:add_cache(Item),
            {ok, ShareId, Bid, Count}
    end.

%% @doc 查看道具分享
-spec look_share(binary(), pos_integer()) -> ok.
look_share(ShareId, SrvId) ->
    case cluster_lib:call(SrvId, say_mgr, get_cache, [ShareId]) of
        {ok, I = #item{main_attr = MainAttr, attr = Attr}} ->
            PushMainAttr = [{attr_data:attr_atom2id(K), V}||{K, V}<-MainAttr],
            PushAttr = [{attr_data:attr_atom2id(K), util:uceil(V*1000)}||{K, V}<-Attr],
            Data = I#item{main_attr = PushMainAttr, attr = PushAttr},
            role:pack_send(10536, {Data});
        _ ->
            notice:alert(?T("分享已过期")),
            ok
    end.

%% 查找物品
check_item(Role, ?item_share_type_partner_artifact, Id, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{artifacts = Artifacts} ->
            Items = [ItemT || {_, ItemT} <- Artifacts],
            case lists:keyfind(Id, #item.id, Items) of
                I = #item{base_id = Bid} ->
                    case check_can_share(Bid) of
                        true -> {ok, I};
                        _ -> {false, ?T("该物品不能分享")}
                    end;
                _ -> {false, ?T("找不到该神器")}
            end
    end;
check_item(Role, ?item_share_type_partner_eqm, Id, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{eqm = Eqms} ->
            Items = [ItemT || ItemT <- Eqms],
            case lists:keyfind(Id, #item.id, Items) of
                I = #item{base_id = Bid} ->
                    case check_can_share(Bid) of
                        true -> {ok, I};
                        _ -> {false, ?T("该物品不能分享")}
                    end;
                _ -> {false, ?T("找不到该装备")}
            end
    end;
check_item(Role, Type, Id, _PartnerId) ->
    case package:fetch(Type, Id, Role) of
        {ok, Item = #item{base_id = Bid}} ->
            case check_can_share(Bid) of
                true -> {ok, Item};
                _ -> {false, ?T("该物品不能分享")}
            end;
        _ ->
            {false, ?T("找不到该物品")}
    end.

check_can_share(Bid) ->
    case item_data:get(Bid) of
        #item_base{can_share = ?true} ->
            true;
        _ ->
            false
    end.
