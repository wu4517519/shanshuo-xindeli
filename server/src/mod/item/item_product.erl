%%----------------------------------------------------
% 道具合成
%% @author yanziqiao<741287960@qq.com>
%%----------------------------------------------------
-module(item_product).
-export([make/3]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("log.hrl").

-define(one_make, 1).         %% 合成一个
-define(multiple_make, 0).    %% 一键合成

%% @doc 道具制作
-spec make(#role{}, pos_integer(), pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
make(Role = #role{lev = Lev}, BaseId, ?one_make) ->
    case item_product_data:get(BaseId) of
        #{lev := NeedLev} when Lev < NeedLev ->
            {false, ?T("等级不足，不能合成")};
        #{loss := Loss, need_items := NeedItems, bid := BaseId} ->
            GL1 = format:val_to_loss(Loss, item_product),
            GL2 = format:val_to_loss(NeedItems, item_product),
            Items = [{BaseId, 1, 1}],
            GL3 = format:val_to_gain(Items, item_product),
            GL = GL1 ++ GL2 ++ GL3,
            case role_gain:do_notice(Role, GL) of
                {false, #loss{msg  = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_item_product, util:fbin("合成:~w个 ~w", [1, BaseId])),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("合成物品不存在")}
    end;
make(Role = #role{lev = Lev}, BaseId, ?multiple_make) ->
    case item_product_data:get(BaseId) of
        #{lev := NeedLev} when Lev < NeedLev ->
            {false, ?T("等级不足，不能合成")};
        #{loss := Loss, need_items := NeedItems, bid := BaseId} ->
            GL1 = format:val_to_loss(Loss, item_product),
            GL2 = format:val_to_loss(NeedItems, item_product),
            Items = [{BaseId, 1, 1}],
            GL3 = format:val_to_gain(Items, item_product),
            GL = GL1 ++ GL2 ++ GL3,
            {NewGL, NRole, Msg, Count} = do_loss(Role, GL, [], 0),
            case NewGL of
                [_ | _] ->
                    notice:assets(NewGL),
                    log:log_gain(NewGL, Role, NRole, ?log_item_product, util:fbin("合成~w个 ~w", [Count, BaseId])),
                    {ok, NRole};
                [] ->
                    {false, Msg};
                _ ->
                    ?ERR("合成物品发生错误 ~w", [NewGL]),
                    {false, ?T("合成物品发生错误")}
            end;
        _ ->
            {false, ?T("合成物品不存在")}
    end;
make(_Role, _BaseId, _) ->
    {false, ?T("合成方式不存在")}.

%% 计算批量消耗物品
do_loss(Role, GL, OldGL, Count) ->
    case role_gain:do(Role, GL) of
        {false, #loss{msg = Msg}} ->
            {OldGL, Role, Msg, Count};
        {false, #gain{msg = Msg}} ->
            {OldGL, Role, Msg, Count};
        {ok, NRole} ->
            do_loss(NRole, GL, GL ++ OldGL, Count + 1)
    end.
