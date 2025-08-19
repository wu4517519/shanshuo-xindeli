%%----------------------------------------------------
%% 定时器数据结构
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------

%% 定时器数据结构
-record(timer, {
        %% 定时器ID
        id                  :: term()
        %% 下次触发时间
        ,timeout = 1000     :: pos_integer()
       %% 回调模块
        ,m                  :: undefined | atom()
        %% 回调函数
        ,f                  :: function() | atom()
        %% 参数函数，在回调时系统会自动在前面添加Role参数
        ,a = []             :: [term()]
        %% 调用次数(-1表示无限次)
        ,times = 1          :: integer()

        %% 下次触发时间(由内部自动设置)
        ,next_tick = 0      :: non_neg_integer()
        %% 设定起始时间(由内部自动设定)
        ,set_time = 1       :: pos_integer()
    }
).

%% 角色中的timer相关数据
-record(rtimer, {
        %% 当前定时器引用
        ref                 :: undefined | reference()
        %% 定时器校验标识
        ,key = 0            :: non_neg_integer()
        %% 已启动的定时器
        ,timers = []        :: [#timer{}]
    }
).

%% 非角色进程timer相关数据
-record(s_timer, {
        %% 当前定时器引用
        ref                 :: undefined | reference()
        %% 已启动的定时器
        ,timers = []        :: [#timer{}]
    }
).
