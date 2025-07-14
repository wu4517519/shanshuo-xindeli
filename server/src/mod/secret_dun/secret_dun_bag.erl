%%----------------------------------------------------
%% 位面背包
%%
%% @author linguohui
%%----------------------------------------------------
-module(secret_dun_bag).
-export([
    push/2
    ,push/3
    ,gain/2
    ,gain/3
    ,loss/3
    ,loss/2
]).
-include("common.hrl").
-include("role.hrl").
-include("secret_dun.hrl").

%% @doc 推送协议
-spec push(#role{}, pos_integer()) -> ok.
push(#role{m_secret_dun = #m_secret_dun{bag = BagList}}, Code = 23112) ->
    sys_conn:pack_send(Code, {BagList}),
    ok;
push(_, _) ->
    ok.

%% @doc 推送协议
-spec push(#role{} | #m_secret_dun{}, pos_integer(), list()) -> ok.
push(_, Code = 23113, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_, Code = 23114, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_, _, _) ->
    ok.

%% @doc 获得物品
-spec gain(#role{} | #m_secret_dun{}, pos_integer(), pos_integer()) -> {ok, #role{} | #m_secret_dun{}} | {false, string()}.
gain(Role = #role{}, BaseId, Num) ->
    gain(Role, [{BaseId, Num}]);
gain(SecretDun = #m_secret_dun{}, BaseId, Num) ->
    gain(SecretDun, [{BaseId, Num}]).

%% @doc 获得物品
-spec gain(#role{} | #m_secret_dun{}, list()) -> {ok, #role{} | #m_secret_dun{}} | {false, string()}.
gain(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{bag = BagList, bag_next_id = NextId}}, GainList) ->
    case do_gain(BagList, NextId, GainList, []) of
        {false, Reason} ->
            {false, Reason};
        {NewBagList, NewNextId, PushList} ->
            NewSecretDun = SecretDun#m_secret_dun{bag_next_id = NewNextId, bag = NewBagList},
            NewRole = Role#role{m_secret_dun = NewSecretDun},
            push(NewRole, 23113, {PushList}),
            {ok, NewRole}
    end;
gain(SecretDun = #m_secret_dun{bag = BagList, bag_next_id = NextId}, GainList) ->
    case do_gain(BagList, NextId, GainList, []) of
        {false, Reason} ->
            {false, Reason};
        {NewBagList, NewNextId, PushList} ->
            NewSecretDun = SecretDun#m_secret_dun{bag_next_id = NewNextId, bag = NewBagList},
            push(NewSecretDun, 23113, {PushList}),
            {ok, NewSecretDun}
    end.

%% @doc 使用物品
-spec loss(#role{}, pos_integer(), pos_integer()) -> {ok, #role{} | #m_secret_dun{}} | {false, string()}.
loss(Role = #role{}, BaseId, Num) ->
    loss(Role, [{BaseId, Num}]);
loss(SecretDun = #m_secret_dun{}, BaseId, Num) ->
    loss(SecretDun, [{BaseId, Num}]).

%% @doc 使用物品
-spec loss(#role{} | #m_secret_dun{}, list()) -> {ok, #role{} | #m_secret_dun{}} | {false, string()}.
loss(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{bag = BagList}}, LossList) ->
    case do_loss(BagList, LossList, [], []) of
        {NewBagList, UpdatePushList, DeletePushList} ->
            NewSecretDun = SecretDun#m_secret_dun{bag = NewBagList},
            NewRole = Role#role{m_secret_dun = NewSecretDun},
            push(NewRole, 23113, {UpdatePushList}),
            push(NewRole, 23114, {DeletePushList}),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end;
loss(SecretDun = #m_secret_dun{bag = BagList}, LossList) ->
    case do_loss(BagList, LossList, [], []) of
        {NewBagList, UpdatePushList, DeletePushList} ->
            NewSecretDun = SecretDun#m_secret_dun{bag = NewBagList},
            push(NewSecretDun, 23113, {UpdatePushList}),
            push(NewSecretDun, 23114, {DeletePushList}),
            {ok, NewSecretDun};
        {false, Reason} ->
            {false, Reason}
    end.


%%%===================================================================
%%% Internal functions
%%%===================================================================
%%执行获得物品
do_gain(BagList, NextId, [], PushList) ->
    {BagList, NextId, PushList};
do_gain(_, _, [{_, Num} | _Rest], _) when Num < 1 ->
    {false, ?T("获得物品的数量错误")};
do_gain(BagList, NextId, [{BaseId, Num} | Rest], PushList) ->
    case do_gain1(BagList, NextId, {BaseId, Num}, [], PushList) of
        {false, Reason} ->
            {false, Reason};
        {NewBagList, NewNextId, NewPushList} ->
            do_gain(NewBagList, NewNextId, Rest, NewPushList)
    end;
do_gain(_, _, _, _) ->
    {false, ?T("参数错误")}.

%%获得物品的数量为0 直接输出物品列表和下一个位置id
do_gain1(BagList, NextId, {_, 0}, NewBagList, PushList) ->
    {BagList ++ NewBagList, NextId, PushList};
%%物品列表为空 则新加新的物品数据 next_id加1
do_gain1([], NextId, {BaseId, Num}, NewBagList, PushList) ->
    case item_data:get_secret_dun_bag_max_num(BaseId) of
        MaxNum when is_integer(MaxNum), Num =< MaxNum ->
            SecretItem = #secret_item{id = NextId, base_id = BaseId, num = Num},
            do_gain1([], NextId + 1, {BaseId, 0}, [SecretItem | NewBagList], [{NextId, BaseId, Num} | PushList]);
        MaxNum when is_integer(MaxNum) ->
            SecretItem = #secret_item{id = NextId, base_id = BaseId, num = MaxNum},
            NewNum = max(0, Num - MaxNum),
            do_gain1([], NextId + 1, {BaseId, NewNum}, [SecretItem | NewBagList], [{NextId, BaseId, MaxNum} | PushList]);
        _ ->
            {false, ?T("没有该物品的数据")}
    end;
%%物品列表中有相同物品 则叠加
do_gain1([SecretItem = #secret_item{base_id = BaseId, num = OldNum, id = Pos} | Rest], NextId, {BaseId, Num}, NewBagList, PushList) ->
    case item_data:get_secret_dun_bag_max_num(BaseId) of
        MaxNum when is_integer(MaxNum), OldNum < MaxNum ->
            case OldNum + Num > MaxNum of
                true ->
                    NewSecretItem = SecretItem#secret_item{num = MaxNum},
                    NewNum = OldNum + Num - MaxNum,
                    do_gain1(Rest, NextId, {BaseId, NewNum}, [NewSecretItem | NewBagList], [{Pos, BaseId, MaxNum} | PushList]);
                _ ->
                    NewSecretItem = SecretItem#secret_item{num = OldNum + Num},
                    do_gain1(Rest, NextId, {BaseId, 0}, [NewSecretItem | NewBagList], [{Pos, BaseId, OldNum + Num} | PushList])
            end;
        MaxNum when is_integer(MaxNum) ->
            do_gain1(Rest, NextId, {BaseId, Num}, [SecretItem | NewBagList], PushList);
        _ ->
            {false, ?T("没有该物品的数据")}
    end;
%%物品列表中不相同的物品 则忽略
do_gain1([SecretItem = #secret_item{} | Rest], NextId, {BaseId, Num}, NewBagList, PushList) ->
    do_gain1(Rest, NextId, {BaseId, Num}, [SecretItem | NewBagList], PushList);
do_gain1(_, _, _, _, _) ->
    {false, ?T("获得物品失败")}.

%%执行使用物品
do_loss(BagList, [], UpdatePushList, DeletePushList) ->
    {BagList, UpdatePushList, DeletePushList};
do_loss(_, [{_, Num} | _], _, _) when Num < 1 ->
    {false, ?T("物品数量错误")};
do_loss(BagList, [{BaseId, Num} | Rest], UpdatePushList, DeletePushList) ->
    case do_loss1(BagList, {BaseId, Num}, UpdatePushList, DeletePushList) of
        {NewBagList, NewUpdatePushList, NewDeletePushList} ->
            do_loss(NewBagList, Rest, NewUpdatePushList, NewDeletePushList);
        {false, Reason} ->
            {false, Reason}
    end;
do_loss(_, _, _, _) ->
    {false, ?T("参数错误")}.

do_loss1(BagList, {_, 0}, UpdatePushList, DeletePushList) ->
    {BagList, UpdatePushList, DeletePushList};
do_loss1(BagList, {BaseId, Num}, UpdatePushList, DeletePushList) ->
    case lists:keyfind(BaseId, #secret_item.base_id, BagList) of
        SecretItem = #secret_item{num = OldNum, id = Pos} when Num < OldNum ->
            NewSecretItem = SecretItem#secret_item{num = OldNum - Num},
            NewBagList = lists:keyreplace(BaseId, #secret_item.base_id, BagList, NewSecretItem),
            do_loss1(NewBagList, {BaseId, 0}, [{Pos, BaseId, OldNum - Num} | UpdatePushList], DeletePushList);
        SecretItem = #secret_item{num = OldNum, id = Pos} ->
            NewBagList = lists:delete(SecretItem, BagList),
            do_loss1(NewBagList, {BaseId, max(0, Num - OldNum)}, UpdatePushList, [Pos | DeletePushList]);
        _ ->
            {false, ?T("道具不足")}
    end;
do_loss1(_, _, _, _) ->
    {false, ?T("参数错误")}.


