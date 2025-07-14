%%----------------------------------------------------
%% 年兽背包
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian_bag).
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
-include("holiday_nian.hrl").

%% @doc 推送协议
-spec push(#role{}, pos_integer()) -> ok.
push(#role{m_holiday_nian = #m_holiday_nian{bag = BagList}}, Code = 28206) ->
    sys_conn:pack_send(Code, {BagList}),
    ok;
push(_, _) ->
    ok.

%% @doc 推送协议
-spec push(#role{} | #m_holiday_nian{}, pos_integer(), list()) -> ok.
push(_, Code = 28207, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_, Code = 28208, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_, _, _) ->
    ok.

%% @doc 获得物品
-spec gain(#role{} | #m_holiday_nian{}, pos_integer(), pos_integer()) -> {ok, #role{} | #m_holiday_nian{}} | {false, string()}.
gain(Role = #role{}, BaseId, Num) ->
    gain(Role, [{BaseId, Num}]);
gain(HolidayNian = #m_holiday_nian{}, BaseId, Num) ->
    gain(HolidayNian, [{BaseId, Num}]).

%% @doc 获得物品
-spec gain(#role{} | #m_holiday_nian{}, list()) -> {ok, #role{} | #m_holiday_nian{}} | {false, string()}.
gain(Role = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{bag = BagList, bag_next_id = NextId}}, GainList) ->
    case do_gain(BagList, NextId, GainList, []) of
        {false, Reason} ->
            {false, Reason};
        {NewBagList, NewNextId, PushList} ->
            NewHolidayNian = HolidayNian#m_holiday_nian{bag_next_id = NewNextId, bag = NewBagList},
            NewRole = Role#role{m_holiday_nian = NewHolidayNian},
            push(NewRole, 28207, {PushList}),
            {ok, NewRole}
    end;
gain(HolidayNian = #m_holiday_nian{bag = BagList, bag_next_id = NextId}, GainList) ->
    case do_gain(BagList, NextId, GainList, []) of
        {false, Reason} ->
            {false, Reason};
        {NewBagList, NewNextId, PushList} ->
            NewHolidayNian = HolidayNian#m_holiday_nian{bag_next_id = NewNextId, bag = NewBagList},
            push(NewHolidayNian, 28207, {PushList}),
            {ok, NewHolidayNian}
    end.

%% @doc 使用物品
-spec loss(#role{}, pos_integer(), pos_integer()) -> {ok, #role{} | #m_holiday_nian{}} | {false, string()}.
loss(Role = #role{}, BaseId, Num) ->
    loss(Role, [{BaseId, Num}]);
loss(HolidayNian = #m_holiday_nian{}, BaseId, Num) ->
    loss(HolidayNian, [{BaseId, Num}]).

%% @doc 使用物品
-spec loss(#role{} | #m_holiday_nian{}, list()) -> {ok, #role{} | #m_holiday_nian{}} | {false, string()}.
loss(Role = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{bag = BagList}}, LossList) ->
    case do_loss(BagList, LossList, [], []) of
        {NewBagList, UpdatePushList, DeletePushList} ->
            NewHolidayNian = HolidayNian#m_holiday_nian{bag = NewBagList},
            NewRole = Role#role{m_holiday_nian = NewHolidayNian},
            push(NewRole, 28207, {UpdatePushList}),
            push(NewRole, 28208, {DeletePushList}),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end;
loss(HolidayNian = #m_holiday_nian{bag = BagList}, LossList) ->
    case do_loss(BagList, LossList, [], []) of
        {NewBagList, UpdatePushList, DeletePushList} ->
            NewHolidayNian = HolidayNian#m_holiday_nian{bag = NewBagList},
            push(NewHolidayNian, 28207, {UpdatePushList}),
            push(NewHolidayNian, 28208, {DeletePushList}),
            {ok, NewHolidayNian};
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
            NianItem = #holiday_nian_item{id = NextId, base_id = BaseId, num = Num},
            do_gain1([], NextId + 1, {BaseId, 0}, [NianItem | NewBagList], [{NextId, BaseId, Num} | PushList]);
        MaxNum when is_integer(MaxNum) ->
            NianItem = #holiday_nian_item{id = NextId, base_id = BaseId, num = MaxNum},
            NewNum = max(0, Num - MaxNum),
            do_gain1([], NextId + 1, {BaseId, NewNum}, [NianItem | NewBagList], [{NextId, BaseId, MaxNum} | PushList]);
        _ ->
            {false, ?T("没有该物品的数据")}
    end;
%%物品列表中有相同物品 则叠加
do_gain1([NianItem = #holiday_nian_item{base_id = BaseId, num = OldNum, id = Pos} | Rest], NextId, {BaseId, Num}, NewBagList, PushList) ->
    case item_data:get_secret_dun_bag_max_num(BaseId) of
        MaxNum when is_integer(MaxNum), OldNum < MaxNum ->
            case OldNum + Num > MaxNum of
                true ->
                    NewNianItem = NianItem#holiday_nian_item{num = MaxNum},
                    NewNum = OldNum + Num - MaxNum,
                    do_gain1(Rest, NextId, {BaseId, NewNum}, [NewNianItem | NewBagList], [{Pos, BaseId, MaxNum} | PushList]);
                _ ->
                    NewNianItem = NianItem#holiday_nian_item{num = OldNum + Num},
                    do_gain1(Rest, NextId, {BaseId, 0}, [NewNianItem | NewBagList], [{Pos, BaseId, OldNum + Num} | PushList])
            end;
        MaxNum when is_integer(MaxNum) ->
            do_gain1(Rest, NextId, {BaseId, Num}, [NianItem | NewBagList], PushList);
        _ ->
            {false, ?T("没有该物品的数据")}
    end;
%%物品列表中不相同的物品 则忽略
do_gain1([NianItem = #holiday_nian_item{} | Rest], NextId, {BaseId, Num}, NewBagList, PushList) ->
    do_gain1(Rest, NextId, {BaseId, Num}, [NianItem | NewBagList], PushList);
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
    case lists:keyfind(BaseId, #holiday_nian_item.base_id, BagList) of
        NianItem = #holiday_nian_item{num = OldNum, id = Pos} when Num < OldNum ->
            NewNianItem = NianItem#holiday_nian_item{num = OldNum - Num},
            NewBagList = lists:keyreplace(BaseId, #holiday_nian_item.base_id, BagList, NewNianItem),
            do_loss1(NewBagList, {BaseId, 0}, [{Pos, BaseId, OldNum - Num} | UpdatePushList], DeletePushList);
        NianItem = #holiday_nian_item{num = OldNum, id = Pos} ->
            NewBagList = lists:delete(NianItem, BagList),
            do_loss1(NewBagList, {BaseId, max(0, Num - OldNum)}, UpdatePushList, [Pos | DeletePushList]);
        _ ->
            {false, ?T("道具不足")}
    end;
do_loss1(_, _, _, _) ->
    {false, ?T("参数错误")}.


