%% ---------------------------------------
%% 数据库查询缓冲结构
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-record(dbb_data,
{
      id                  %% reference()
    , sql = undefined    %% binary()
    , args = []          %% [term()]
}
).
